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

  /// No description provided for @healthOpenComponentGallery.
  ///
  /// In tr, this message translates to:
  /// **'Bileşen galerisi'**
  String get healthOpenComponentGallery;

  /// No description provided for @connectionConnect.
  ///
  /// In tr, this message translates to:
  /// **'Network'**
  String get connectionConnect;

  /// No description provided for @connectionRequestSent.
  ///
  /// In tr, this message translates to:
  /// **'İstek gönderildi'**
  String get connectionRequestSent;

  /// No description provided for @connectionAccept.
  ///
  /// In tr, this message translates to:
  /// **'Kabul et'**
  String get connectionAccept;

  /// No description provided for @connectionDisconnect.
  ///
  /// In tr, this message translates to:
  /// **'UnNetwork'**
  String get connectionDisconnect;

  /// No description provided for @avatarAddStory.
  ///
  /// In tr, this message translates to:
  /// **'Hikayene ekle'**
  String get avatarAddStory;

  /// No description provided for @avatarOf.
  ///
  /// In tr, this message translates to:
  /// **'{name} profil fotoğrafı'**
  String avatarOf(String name);

  /// No description provided for @postLike.
  ///
  /// In tr, this message translates to:
  /// **'Beğen'**
  String get postLike;

  /// No description provided for @postUnlike.
  ///
  /// In tr, this message translates to:
  /// **'Beğeniyi geri al'**
  String get postUnlike;

  /// No description provided for @postComment.
  ///
  /// In tr, this message translates to:
  /// **'Yorum yap'**
  String get postComment;

  /// No description provided for @postShare.
  ///
  /// In tr, this message translates to:
  /// **'Paylaş'**
  String get postShare;

  /// No description provided for @postOptions.
  ///
  /// In tr, this message translates to:
  /// **'Gönderi seçenekleri'**
  String get postOptions;

  /// No description provided for @postViewAllComments.
  ///
  /// In tr, this message translates to:
  /// **'{count, plural, =1{1 yorumu gör} other{{count} yorumun tümünü gör}}'**
  String postViewAllComments(int count);

  /// No description provided for @postPlayVideo.
  ///
  /// In tr, this message translates to:
  /// **'Videoyu oynat'**
  String get postPlayVideo;

  /// No description provided for @postMuteVideo.
  ///
  /// In tr, this message translates to:
  /// **'Sesi kapat'**
  String get postMuteVideo;

  /// No description provided for @postUnmuteVideo.
  ///
  /// In tr, this message translates to:
  /// **'Sesi aç'**
  String get postUnmuteVideo;

  /// No description provided for @navHome.
  ///
  /// In tr, this message translates to:
  /// **'Anasayfa'**
  String get navHome;

  /// No description provided for @navCityWall.
  ///
  /// In tr, this message translates to:
  /// **'Kent Duvarı'**
  String get navCityWall;

  /// No description provided for @navMecraa.
  ///
  /// In tr, this message translates to:
  /// **'Mecraa Servisleri'**
  String get navMecraa;

  /// No description provided for @navMessages.
  ///
  /// In tr, this message translates to:
  /// **'Mesajlar'**
  String get navMessages;

  /// No description provided for @navProfile.
  ///
  /// In tr, this message translates to:
  /// **'Profil'**
  String get navProfile;

  /// No description provided for @servicesTitle.
  ///
  /// In tr, this message translates to:
  /// **'Mecraa Servisleri'**
  String get servicesTitle;

  /// No description provided for @servicesClose.
  ///
  /// In tr, this message translates to:
  /// **'Menüyü kapat'**
  String get servicesClose;

  /// No description provided for @servicesComingSoon.
  ///
  /// In tr, this message translates to:
  /// **'Yakında'**
  String get servicesComingSoon;

  /// No description provided for @serviceFood.
  ///
  /// In tr, this message translates to:
  /// **'Yemek'**
  String get serviceFood;

  /// No description provided for @serviceShops.
  ///
  /// In tr, this message translates to:
  /// **'Esnaf'**
  String get serviceShops;

  /// No description provided for @serviceFlowers.
  ///
  /// In tr, this message translates to:
  /// **'Çiçek'**
  String get serviceFlowers;

  /// No description provided for @serviceRealEstate.
  ///
  /// In tr, this message translates to:
  /// **'Emlak'**
  String get serviceRealEstate;

  /// No description provided for @serviceAutomotive.
  ///
  /// In tr, this message translates to:
  /// **'Otomotiv'**
  String get serviceAutomotive;

  /// No description provided for @serviceCourier.
  ///
  /// In tr, this message translates to:
  /// **'Kurye'**
  String get serviceCourier;

  /// No description provided for @serviceAppointments.
  ///
  /// In tr, this message translates to:
  /// **'Randevu'**
  String get serviceAppointments;

  /// No description provided for @serviceLodging.
  ///
  /// In tr, this message translates to:
  /// **'Konaklama'**
  String get serviceLodging;

  /// No description provided for @serviceTaxi.
  ///
  /// In tr, this message translates to:
  /// **'Taksi'**
  String get serviceTaxi;

  /// No description provided for @serviceCareers.
  ///
  /// In tr, this message translates to:
  /// **'Kariyer'**
  String get serviceCareers;

  /// No description provided for @serviceMarketplace.
  ///
  /// In tr, this message translates to:
  /// **'Al/Sat'**
  String get serviceMarketplace;

  /// No description provided for @galleryTitle.
  ///
  /// In tr, this message translates to:
  /// **'Bileşen galerisi'**
  String get galleryTitle;

  /// No description provided for @galleryAvatars.
  ///
  /// In tr, this message translates to:
  /// **'Kart avatar'**
  String get galleryAvatars;

  /// No description provided for @galleryIconButtons.
  ///
  /// In tr, this message translates to:
  /// **'Simge düğmeleri'**
  String get galleryIconButtons;

  /// No description provided for @galleryConnection.
  ///
  /// In tr, this message translates to:
  /// **'Bağlantı düğmesi'**
  String get galleryConnection;

  /// No description provided for @galleryPosts.
  ///
  /// In tr, this message translates to:
  /// **'Gönderi kartı'**
  String get galleryPosts;

  /// No description provided for @galleryServices.
  ///
  /// In tr, this message translates to:
  /// **'Servis çekmecesi'**
  String get galleryServices;

  /// No description provided for @galleryOpenServices.
  ///
  /// In tr, this message translates to:
  /// **'Çekmeceyi aç'**
  String get galleryOpenServices;

  /// No description provided for @gallerySampleDistrict.
  ///
  /// In tr, this message translates to:
  /// **'Kadıköy, İstanbul'**
  String get gallerySampleDistrict;

  /// No description provided for @gallerySamplePlaceOne.
  ///
  /// In tr, this message translates to:
  /// **'Montag Coffee, Moda'**
  String get gallerySamplePlaceOne;

  /// No description provided for @gallerySamplePlaceTwo.
  ///
  /// In tr, this message translates to:
  /// **'Yeldeğirmeni, Kadıköy'**
  String get gallerySamplePlaceTwo;

  /// No description provided for @gallerySampleCaptionPhoto.
  ///
  /// In tr, this message translates to:
  /// **'Pazar sabahı soğuk demleme ve sade bir masa. #moda #kahve'**
  String get gallerySampleCaptionPhoto;

  /// No description provided for @gallerySampleCaptionVideo.
  ///
  /// In tr, this message translates to:
  /// **'Moda sahilinde gün batımı, martılar ve vapur sesi. #kadıköy'**
  String get gallerySampleCaptionVideo;

  /// No description provided for @gallerySampleCaptionText.
  ///
  /// In tr, this message translates to:
  /// **'Bu akşam Yeldeğirmeni\'nde açık hava sineması var, gelen olur mu?'**
  String get gallerySampleCaptionText;

  /// No description provided for @gallerySampleTimeHours.
  ///
  /// In tr, this message translates to:
  /// **'{hours} SA'**
  String gallerySampleTimeHours(int hours);

  /// No description provided for @gallerySampleNotifications.
  ///
  /// In tr, this message translates to:
  /// **'Bildirimler'**
  String get gallerySampleNotifications;

  /// No description provided for @gallerySampleSearch.
  ///
  /// In tr, this message translates to:
  /// **'Ara'**
  String get gallerySampleSearch;

  /// No description provided for @gallerySampleCreate.
  ///
  /// In tr, this message translates to:
  /// **'Oluştur'**
  String get gallerySampleCreate;

  /// No description provided for @authLoginTitle.
  ///
  /// In tr, this message translates to:
  /// **'Mecraa\'ya giriş yap'**
  String get authLoginTitle;

  /// No description provided for @authLoginBody.
  ///
  /// In tr, this message translates to:
  /// **'Telefon numaran, kullanıcı adın ya da e-posta adresinle giriş yap.'**
  String get authLoginBody;

  /// No description provided for @authIdentifierLabel.
  ///
  /// In tr, this message translates to:
  /// **'Telefon, kullanıcı adı ya da e-posta'**
  String get authIdentifierLabel;

  /// No description provided for @authIdentifierRequired.
  ///
  /// In tr, this message translates to:
  /// **'Telefon numaranı, kullanıcı adını ya da e-posta adresini gir.'**
  String get authIdentifierRequired;

  /// No description provided for @authPasswordLabel.
  ///
  /// In tr, this message translates to:
  /// **'Şifre'**
  String get authPasswordLabel;

  /// No description provided for @authPasswordRequired.
  ///
  /// In tr, this message translates to:
  /// **'Şifreni gir.'**
  String get authPasswordRequired;

  /// No description provided for @authPasswordHelper.
  ///
  /// In tr, this message translates to:
  /// **'En az 8 karakter.'**
  String get authPasswordHelper;

  /// No description provided for @authPasswordTooShort.
  ///
  /// In tr, this message translates to:
  /// **'Şifre en az 8 karakter olmalı.'**
  String get authPasswordTooShort;

  /// No description provided for @authShowPassword.
  ///
  /// In tr, this message translates to:
  /// **'Şifreyi göster'**
  String get authShowPassword;

  /// No description provided for @authHidePassword.
  ///
  /// In tr, this message translates to:
  /// **'Şifreyi gizle'**
  String get authHidePassword;

  /// No description provided for @authLoginSubmit.
  ///
  /// In tr, this message translates to:
  /// **'Giriş yap'**
  String get authLoginSubmit;

  /// No description provided for @authForgotPassword.
  ///
  /// In tr, this message translates to:
  /// **'Şifremi unuttum'**
  String get authForgotPassword;

  /// No description provided for @authNoAccount.
  ///
  /// In tr, this message translates to:
  /// **'Hesabın yok mu?'**
  String get authNoAccount;

  /// No description provided for @authSignUp.
  ///
  /// In tr, this message translates to:
  /// **'Kaydol'**
  String get authSignUp;

  /// No description provided for @authHaveAccount.
  ///
  /// In tr, this message translates to:
  /// **'Zaten hesabın var mı?'**
  String get authHaveAccount;

  /// No description provided for @authPhoneTitle.
  ///
  /// In tr, this message translates to:
  /// **'Hesap oluştur'**
  String get authPhoneTitle;

  /// No description provided for @authPhoneBody.
  ///
  /// In tr, this message translates to:
  /// **'Numarana SMS ile 6 haneli bir doğrulama kodu göndereceğiz.'**
  String get authPhoneBody;

  /// No description provided for @authResetTitle.
  ///
  /// In tr, this message translates to:
  /// **'Şifreni yenile'**
  String get authResetTitle;

  /// No description provided for @authResetBody.
  ///
  /// In tr, this message translates to:
  /// **'Hesabının telefon numarasını gir. SMS ile 6 haneli bir kod göndereceğiz.'**
  String get authResetBody;

  /// No description provided for @authResetCodeTitle.
  ///
  /// In tr, this message translates to:
  /// **'Yeni şifreni belirle'**
  String get authResetCodeTitle;

  /// No description provided for @authResetCodeBody.
  ///
  /// In tr, this message translates to:
  /// **'{phone} numarasına gönderdiğimiz kodu gir ve yeni şifreni yaz.'**
  String authResetCodeBody(String phone);

  /// No description provided for @authNewPasswordLabel.
  ///
  /// In tr, this message translates to:
  /// **'Yeni şifre'**
  String get authNewPasswordLabel;

  /// No description provided for @authResetSubmit.
  ///
  /// In tr, this message translates to:
  /// **'Şifreyi yenile'**
  String get authResetSubmit;

  /// No description provided for @authErrorCredentials.
  ///
  /// In tr, this message translates to:
  /// **'Bilgiler hatalı. Kontrol edip tekrar dene.'**
  String get authErrorCredentials;

  /// No description provided for @authErrorLocked.
  ///
  /// In tr, this message translates to:
  /// **'Çok fazla hatalı deneme yapıldı. {minutes} dakika sonra tekrar dene.'**
  String authErrorLocked(int minutes);

  /// No description provided for @authErrorPhoneRegistered.
  ///
  /// In tr, this message translates to:
  /// **'Bu numarayla bir hesap var. Giriş yap ya da şifreni yenile.'**
  String get authErrorPhoneRegistered;

  /// No description provided for @authErrorAccountNotFound.
  ///
  /// In tr, this message translates to:
  /// **'Bu numarayla kayıtlı bir hesap yok.'**
  String get authErrorAccountNotFound;

  /// No description provided for @authPhoneLabel.
  ///
  /// In tr, this message translates to:
  /// **'Telefon numarası'**
  String get authPhoneLabel;

  /// No description provided for @authPhoneHint.
  ///
  /// In tr, this message translates to:
  /// **'5XX XXX XX XX'**
  String get authPhoneHint;

  /// No description provided for @authPhoneInvalid.
  ///
  /// In tr, this message translates to:
  /// **'Geçerli bir cep telefonu numarası gir.'**
  String get authPhoneInvalid;

  /// No description provided for @authSendCode.
  ///
  /// In tr, this message translates to:
  /// **'Kod gönder'**
  String get authSendCode;

  /// No description provided for @authCodeTitle.
  ///
  /// In tr, this message translates to:
  /// **'Doğrulama kodunu gir'**
  String get authCodeTitle;

  /// No description provided for @authCodeBody.
  ///
  /// In tr, this message translates to:
  /// **'{phone} numarasına gönderdiğimiz 6 haneli kodu gir.'**
  String authCodeBody(String phone);

  /// No description provided for @authCodeLabel.
  ///
  /// In tr, this message translates to:
  /// **'Doğrulama kodu'**
  String get authCodeLabel;

  /// No description provided for @authVerify.
  ///
  /// In tr, this message translates to:
  /// **'Doğrula'**
  String get authVerify;

  /// No description provided for @authResend.
  ///
  /// In tr, this message translates to:
  /// **'Kodu yeniden gönder'**
  String get authResend;

  /// No description provided for @authResendIn.
  ///
  /// In tr, this message translates to:
  /// **'Yeniden gönder ({time})'**
  String authResendIn(String time);

  /// No description provided for @authChangeNumber.
  ///
  /// In tr, this message translates to:
  /// **'Numarayı değiştir'**
  String get authChangeNumber;

  /// No description provided for @authCodeSent.
  ///
  /// In tr, this message translates to:
  /// **'Yeni kod gönderildi.'**
  String get authCodeSent;

  /// No description provided for @authErrorCodeInvalid.
  ///
  /// In tr, this message translates to:
  /// **'{count, plural, =0{Kod hatalı.} other{Kod hatalı. {count} deneme hakkın kaldı.}}'**
  String authErrorCodeInvalid(int count);

  /// No description provided for @authErrorCodeExpired.
  ///
  /// In tr, this message translates to:
  /// **'Kodun süresi doldu. Yeni bir kod iste.'**
  String get authErrorCodeExpired;

  /// No description provided for @authErrorAttempts.
  ///
  /// In tr, this message translates to:
  /// **'Çok fazla hatalı deneme yapıldı. Yeni bir kod iste.'**
  String get authErrorAttempts;

  /// No description provided for @authErrorResendTooSoon.
  ///
  /// In tr, this message translates to:
  /// **'Az önce bir kod gönderildi. Biraz bekleyip tekrar dene.'**
  String get authErrorResendTooSoon;

  /// No description provided for @authErrorRateLimited.
  ///
  /// In tr, this message translates to:
  /// **'Bu numara için çok fazla kod istendi. Daha sonra tekrar dene.'**
  String get authErrorRateLimited;

  /// No description provided for @authErrorSms.
  ///
  /// In tr, this message translates to:
  /// **'SMS gönderilemedi. Biraz sonra tekrar dene.'**
  String get authErrorSms;

  /// No description provided for @authErrorSuspended.
  ///
  /// In tr, this message translates to:
  /// **'Bu hesap askıya alınmış.'**
  String get authErrorSuspended;

  /// No description provided for @authErrorNetwork.
  ///
  /// In tr, this message translates to:
  /// **'Sunucuya ulaşılamadı. Bağlantını kontrol edip tekrar dene.'**
  String get authErrorNetwork;

  /// No description provided for @authErrorUnknown.
  ///
  /// In tr, this message translates to:
  /// **'Bir şeyler ters gitti. Tekrar dene.'**
  String get authErrorUnknown;

  /// No description provided for @authLogout.
  ///
  /// In tr, this message translates to:
  /// **'Çıkış yap'**
  String get authLogout;

  /// No description provided for @authSignedInAs.
  ///
  /// In tr, this message translates to:
  /// **'Oturum: {phone}'**
  String authSignedInAs(String phone);

  /// No description provided for @locationTitle.
  ///
  /// In tr, this message translates to:
  /// **'Hangi ilçedesin?'**
  String get locationTitle;

  /// No description provided for @locationBody.
  ///
  /// In tr, this message translates to:
  /// **'Kent Duvarı bulunduğun ilçeye göre çalışır. Konumunu yalnızca ilçeni bulmak için kullanırız; tam konumun saklanmaz.'**
  String get locationBody;

  /// No description provided for @locationUse.
  ///
  /// In tr, this message translates to:
  /// **'Konumumu kullan'**
  String get locationUse;

  /// No description provided for @locationPickManually.
  ///
  /// In tr, this message translates to:
  /// **'İlçemi kendim seçeyim'**
  String get locationPickManually;

  /// No description provided for @locationFinding.
  ///
  /// In tr, this message translates to:
  /// **'İlçen bulunuyor…'**
  String get locationFinding;

  /// No description provided for @locationFoundTitle.
  ///
  /// In tr, this message translates to:
  /// **'İlçen: {district}'**
  String locationFoundTitle(String district);

  /// No description provided for @locationFoundBody.
  ///
  /// In tr, this message translates to:
  /// **'{district}, {province}. Kent Duvarı\'nda bu ilçenin gönderilerini göreceksin.'**
  String locationFoundBody(String district, String province);

  /// No description provided for @locationContinue.
  ///
  /// In tr, this message translates to:
  /// **'Devam et'**
  String get locationContinue;

  /// No description provided for @locationRetry.
  ///
  /// In tr, this message translates to:
  /// **'Tekrar dene'**
  String get locationRetry;

  /// No description provided for @locationOpenSettings.
  ///
  /// In tr, this message translates to:
  /// **'Ayarları aç'**
  String get locationOpenSettings;

  /// No description provided for @locationErrorDenied.
  ///
  /// In tr, this message translates to:
  /// **'Konum izni verilmedi. Tekrar deneyebilir ya da ilçeni kendin seçebilirsin.'**
  String get locationErrorDenied;

  /// No description provided for @locationErrorDeniedForever.
  ///
  /// In tr, this message translates to:
  /// **'Konum izni kapalı. Ayarlardan Mecraa için konum iznini açabilir ya da ilçeni kendin seçebilirsin.'**
  String get locationErrorDeniedForever;

  /// No description provided for @locationErrorServiceOff.
  ///
  /// In tr, this message translates to:
  /// **'Cihazının konum servisi kapalı. Ayarlardan açabilir ya da ilçeni kendin seçebilirsin.'**
  String get locationErrorServiceOff;

  /// No description provided for @locationErrorUnavailable.
  ///
  /// In tr, this message translates to:
  /// **'Konumun alınamadı. Tekrar dene ya da ilçeni kendin seç.'**
  String get locationErrorUnavailable;

  /// No description provided for @locationErrorUnsupported.
  ///
  /// In tr, this message translates to:
  /// **'Bulunduğun konum Mecraa\'nın hizmet verdiği bir ilçede değil. İlçeni kendin seçebilirsin.'**
  String get locationErrorUnsupported;

  /// No description provided for @locationErrorNetwork.
  ///
  /// In tr, this message translates to:
  /// **'Sunucuya ulaşılamadı. Bağlantını kontrol edip tekrar dene.'**
  String get locationErrorNetwork;

  /// No description provided for @locationErrorUnknown.
  ///
  /// In tr, this message translates to:
  /// **'Bir şeyler ters gitti. Tekrar dene.'**
  String get locationErrorUnknown;

  /// No description provided for @locationAttribution.
  ///
  /// In tr, this message translates to:
  /// **'İlçe sınırları © OpenStreetMap katkıcıları'**
  String get locationAttribution;

  /// No description provided for @locationDistrictLabel.
  ///
  /// In tr, this message translates to:
  /// **'{district}, {province}'**
  String locationDistrictLabel(String district, String province);

  /// No description provided for @locationCurrentDistrict.
  ///
  /// In tr, this message translates to:
  /// **'İlçe: {label}'**
  String locationCurrentDistrict(String label);

  /// No description provided for @pickerProvinceTitle.
  ///
  /// In tr, this message translates to:
  /// **'İl seç'**
  String get pickerProvinceTitle;

  /// No description provided for @pickerDistrictTitle.
  ///
  /// In tr, this message translates to:
  /// **'{province}: ilçe seç'**
  String pickerDistrictTitle(String province);

  /// No description provided for @pickerLoadError.
  ///
  /// In tr, this message translates to:
  /// **'Liste yüklenemedi.'**
  String get pickerLoadError;

  /// No description provided for @profileSetupTitle.
  ///
  /// In tr, this message translates to:
  /// **'Profilini oluştur'**
  String get profileSetupTitle;

  /// No description provided for @profileSetupBody.
  ///
  /// In tr, this message translates to:
  /// **'Kullanıcı adını, adını, e-posta adresini ve şifreni belirle. Hepsini sonradan değiştirebilirsin.'**
  String get profileSetupBody;

  /// No description provided for @profileEmailLabel.
  ///
  /// In tr, this message translates to:
  /// **'E-posta'**
  String get profileEmailLabel;

  /// No description provided for @profileEmailInvalid.
  ///
  /// In tr, this message translates to:
  /// **'Geçerli bir e-posta adresi gir.'**
  String get profileEmailInvalid;

  /// No description provided for @profileEmailTaken.
  ///
  /// In tr, this message translates to:
  /// **'Bu e-posta adresi kullanılıyor.'**
  String get profileEmailTaken;

  /// No description provided for @profileSetupSubmit.
  ///
  /// In tr, this message translates to:
  /// **'Devam et'**
  String get profileSetupSubmit;

  /// No description provided for @profileUsernameLabel.
  ///
  /// In tr, this message translates to:
  /// **'Kullanıcı adı'**
  String get profileUsernameLabel;

  /// No description provided for @profileUsernameHelper.
  ///
  /// In tr, this message translates to:
  /// **'3–30 karakter: küçük harf, rakam, nokta ve alt çizgi.'**
  String get profileUsernameHelper;

  /// No description provided for @profileUsernameAvailable.
  ///
  /// In tr, this message translates to:
  /// **'Bu kullanıcı adı uygun.'**
  String get profileUsernameAvailable;

  /// No description provided for @profileUsernameInvalid.
  ///
  /// In tr, this message translates to:
  /// **'3–30 karakter olmalı; yalnızca küçük harf (Türkçe karakter olmadan), rakam, nokta ve alt çizgi içerebilir. Nokta ile başlayamaz ya da bitemez.'**
  String get profileUsernameInvalid;

  /// No description provided for @profileUsernameTaken.
  ///
  /// In tr, this message translates to:
  /// **'Bu kullanıcı adı alınmış.'**
  String get profileUsernameTaken;

  /// No description provided for @profileUsernameReserved.
  ///
  /// In tr, this message translates to:
  /// **'Bu kullanıcı adı kullanılamıyor.'**
  String get profileUsernameReserved;

  /// No description provided for @profileDisplayNameLabel.
  ///
  /// In tr, this message translates to:
  /// **'Ad'**
  String get profileDisplayNameLabel;

  /// No description provided for @profileDisplayNameRequired.
  ///
  /// In tr, this message translates to:
  /// **'Adını yaz.'**
  String get profileDisplayNameRequired;

  /// No description provided for @profileBioLabel.
  ///
  /// In tr, this message translates to:
  /// **'Biyografi (isteğe bağlı)'**
  String get profileBioLabel;

  /// No description provided for @profileEdit.
  ///
  /// In tr, this message translates to:
  /// **'Profili düzenle'**
  String get profileEdit;

  /// No description provided for @profileEditTitle.
  ///
  /// In tr, this message translates to:
  /// **'Profili düzenle'**
  String get profileEditTitle;

  /// No description provided for @profileSave.
  ///
  /// In tr, this message translates to:
  /// **'Kaydet'**
  String get profileSave;

  /// No description provided for @profileSaved.
  ///
  /// In tr, this message translates to:
  /// **'Profil güncellendi.'**
  String get profileSaved;

  /// No description provided for @profileDiscardTitle.
  ///
  /// In tr, this message translates to:
  /// **'Değişiklikler kaydedilmedi'**
  String get profileDiscardTitle;

  /// No description provided for @profileDiscardBody.
  ///
  /// In tr, this message translates to:
  /// **'Çıkarsan yaptığın değişiklikler kaybolur.'**
  String get profileDiscardBody;

  /// No description provided for @profileDiscardKeep.
  ///
  /// In tr, this message translates to:
  /// **'Düzenlemeye devam et'**
  String get profileDiscardKeep;

  /// No description provided for @profileDiscardConfirm.
  ///
  /// In tr, this message translates to:
  /// **'Vazgeç'**
  String get profileDiscardConfirm;

  /// No description provided for @profileErrorInvalid.
  ///
  /// In tr, this message translates to:
  /// **'Bilgileri kontrol edip tekrar dene.'**
  String get profileErrorInvalid;

  /// No description provided for @profileErrorNetwork.
  ///
  /// In tr, this message translates to:
  /// **'Sunucuya ulaşılamadı. Bağlantını kontrol edip tekrar dene.'**
  String get profileErrorNetwork;

  /// No description provided for @profileErrorUnknown.
  ///
  /// In tr, this message translates to:
  /// **'Bir şeyler ters gitti. Tekrar dene.'**
  String get profileErrorUnknown;

  /// No description provided for @profileLoadError.
  ///
  /// In tr, this message translates to:
  /// **'Profil güncellenemedi; son bilinen bilgiler gösteriliyor.'**
  String get profileLoadError;

  /// No description provided for @profileMenu.
  ///
  /// In tr, this message translates to:
  /// **'Menü'**
  String get profileMenu;

  /// No description provided for @profileMenuDeveloper.
  ///
  /// In tr, this message translates to:
  /// **'Geliştirici ekranı'**
  String get profileMenuDeveloper;

  /// No description provided for @profileStatScore.
  ///
  /// In tr, this message translates to:
  /// **'Etkileşim Puanı'**
  String get profileStatScore;

  /// No description provided for @profileStatPosts.
  ///
  /// In tr, this message translates to:
  /// **'Gönderi'**
  String get profileStatPosts;

  /// No description provided for @profileStatNetwork.
  ///
  /// In tr, this message translates to:
  /// **'Network'**
  String get profileStatNetwork;

  /// No description provided for @profileTabPosts.
  ///
  /// In tr, this message translates to:
  /// **'Gönderiler'**
  String get profileTabPosts;

  /// No description provided for @profileTabVideos.
  ///
  /// In tr, this message translates to:
  /// **'Videolar'**
  String get profileTabVideos;

  /// No description provided for @profileTabTagged.
  ///
  /// In tr, this message translates to:
  /// **'Etiketlenenler'**
  String get profileTabTagged;

  /// No description provided for @profilePostsEmptyTitle.
  ///
  /// In tr, this message translates to:
  /// **'Henüz gönderi yok'**
  String get profilePostsEmptyTitle;

  /// No description provided for @profilePostsEmptyBody.
  ///
  /// In tr, this message translates to:
  /// **'Paylaştığın fotoğraf ve yazılar burada görünecek.'**
  String get profilePostsEmptyBody;

  /// No description provided for @profileVideosEmptyTitle.
  ///
  /// In tr, this message translates to:
  /// **'Henüz video yok'**
  String get profileVideosEmptyTitle;

  /// No description provided for @profileVideosEmptyBody.
  ///
  /// In tr, this message translates to:
  /// **'Paylaştığın videolar burada görünecek.'**
  String get profileVideosEmptyBody;

  /// No description provided for @profileTaggedEmptyTitle.
  ///
  /// In tr, this message translates to:
  /// **'Etiketlenen gönderiler'**
  String get profileTaggedEmptyTitle;

  /// No description provided for @profileTaggedEmptyBody.
  ///
  /// In tr, this message translates to:
  /// **'Diğer kullanıcılar seni fotoğraf veya videolara etiketlediğinde burada görünecek.'**
  String get profileTaggedEmptyBody;

  /// No description provided for @userProfileNotFoundTitle.
  ///
  /// In tr, this message translates to:
  /// **'Kullanıcı bulunamadı'**
  String get userProfileNotFoundTitle;

  /// No description provided for @userProfileNotFoundBody.
  ///
  /// In tr, this message translates to:
  /// **'Bu kullanıcı adıyla bir hesap yok ya da hesap artık kullanılamıyor.'**
  String get userProfileNotFoundBody;

  /// No description provided for @userProfileLoadError.
  ///
  /// In tr, this message translates to:
  /// **'Profil yüklenemedi.'**
  String get userProfileLoadError;

  /// No description provided for @userProfileRefreshError.
  ///
  /// In tr, this message translates to:
  /// **'Profil güncellenemedi; son bilinen bilgiler gösteriliyor.'**
  String get userProfileRefreshError;

  /// No description provided for @userProfilePostsEmptyBody.
  ///
  /// In tr, this message translates to:
  /// **'{username} henüz gönderi paylaşmadı.'**
  String userProfilePostsEmptyBody(String username);

  /// No description provided for @userProfileVideosEmptyBody.
  ///
  /// In tr, this message translates to:
  /// **'{username} henüz video paylaşmadı.'**
  String userProfileVideosEmptyBody(String username);

  /// No description provided for @userProfileTaggedEmptyBody.
  ///
  /// In tr, this message translates to:
  /// **'{username} kullanıcısının etiketlendiği paylaşımlar burada listelenir.'**
  String userProfileTaggedEmptyBody(String username);

  /// No description provided for @devOpenProfile.
  ///
  /// In tr, this message translates to:
  /// **'Profil aç'**
  String get devOpenProfile;

  /// No description provided for @devOpenProfileField.
  ///
  /// In tr, this message translates to:
  /// **'Kullanıcı adı'**
  String get devOpenProfileField;

  /// No description provided for @devOpenProfileSubmit.
  ///
  /// In tr, this message translates to:
  /// **'Aç'**
  String get devOpenProfileSubmit;

  /// No description provided for @devOpenProfileCancel.
  ///
  /// In tr, this message translates to:
  /// **'Vazgeç'**
  String get devOpenProfileCancel;

  /// No description provided for @timeAgoNow.
  ///
  /// In tr, this message translates to:
  /// **'ŞİMDİ'**
  String get timeAgoNow;

  /// No description provided for @timeAgoMinutes.
  ///
  /// In tr, this message translates to:
  /// **'{minutes} DK'**
  String timeAgoMinutes(int minutes);

  /// No description provided for @timeAgoHours.
  ///
  /// In tr, this message translates to:
  /// **'{hours} SA'**
  String timeAgoHours(int hours);

  /// No description provided for @timeAgoDays.
  ///
  /// In tr, this message translates to:
  /// **'{days} G'**
  String timeAgoDays(int days);

  /// No description provided for @createPostOpen.
  ///
  /// In tr, this message translates to:
  /// **'Yeni gönderi'**
  String get createPostOpen;

  /// No description provided for @createPostTitle.
  ///
  /// In tr, this message translates to:
  /// **'Yeni Gönderi'**
  String get createPostTitle;

  /// No description provided for @createPostClose.
  ///
  /// In tr, this message translates to:
  /// **'Kapat'**
  String get createPostClose;

  /// No description provided for @createPostShare.
  ///
  /// In tr, this message translates to:
  /// **'Paylaş'**
  String get createPostShare;

  /// No description provided for @createPostSubmit.
  ///
  /// In tr, this message translates to:
  /// **'Gönderiyi Paylaş'**
  String get createPostSubmit;

  /// No description provided for @createPostSubmitting.
  ///
  /// In tr, this message translates to:
  /// **'Paylaşılıyor…'**
  String get createPostSubmitting;

  /// No description provided for @createPostTabPhoto.
  ///
  /// In tr, this message translates to:
  /// **'Fotoğraf'**
  String get createPostTabPhoto;

  /// No description provided for @createPostTabVideo.
  ///
  /// In tr, this message translates to:
  /// **'Video'**
  String get createPostTabVideo;

  /// No description provided for @createPostTabText.
  ///
  /// In tr, this message translates to:
  /// **'Metin'**
  String get createPostTabText;

  /// No description provided for @createPostPickPhoto.
  ///
  /// In tr, this message translates to:
  /// **'Fotoğraf seç'**
  String get createPostPickPhoto;

  /// No description provided for @createPostPickPhotoHint.
  ///
  /// In tr, this message translates to:
  /// **'Galeriden seç ya da yeni bir fotoğraf çek.'**
  String get createPostPickPhotoHint;

  /// No description provided for @profileAvatarAdd.
  ///
  /// In tr, this message translates to:
  /// **'Fotoğraf ekle'**
  String get profileAvatarAdd;

  /// No description provided for @profileAvatarChange.
  ///
  /// In tr, this message translates to:
  /// **'Fotoğrafı değiştir'**
  String get profileAvatarChange;

  /// No description provided for @profileAvatarRemove.
  ///
  /// In tr, this message translates to:
  /// **'Fotoğrafı kaldır'**
  String get profileAvatarRemove;

  /// No description provided for @profileAvatarSaving.
  ///
  /// In tr, this message translates to:
  /// **'Profil fotoğrafı kaydediliyor'**
  String get profileAvatarSaving;

  /// No description provided for @createPostChangePhoto.
  ///
  /// In tr, this message translates to:
  /// **'Fotoğrafı değiştir'**
  String get createPostChangePhoto;

  /// No description provided for @createPostRemovePhoto.
  ///
  /// In tr, this message translates to:
  /// **'Fotoğrafı kaldır'**
  String get createPostRemovePhoto;

  /// No description provided for @createPostPhotoPreview.
  ///
  /// In tr, this message translates to:
  /// **'Seçilen fotoğraf'**
  String get createPostPhotoPreview;

  /// No description provided for @createPostFromGallery.
  ///
  /// In tr, this message translates to:
  /// **'Galeriden seç'**
  String get createPostFromGallery;

  /// No description provided for @createPostFromCamera.
  ///
  /// In tr, this message translates to:
  /// **'Fotoğraf çek'**
  String get createPostFromCamera;

  /// No description provided for @createPostCaptionLabel.
  ///
  /// In tr, this message translates to:
  /// **'Açıklama'**
  String get createPostCaptionLabel;

  /// No description provided for @createPostCaptionHint.
  ///
  /// In tr, this message translates to:
  /// **'Bir açıklama yaz…'**
  String get createPostCaptionHint;

  /// No description provided for @createPostTextLabel.
  ///
  /// In tr, this message translates to:
  /// **'Metin gönderisi'**
  String get createPostTextLabel;

  /// No description provided for @createPostTextHint.
  ///
  /// In tr, this message translates to:
  /// **'Bugün kentte ne var?'**
  String get createPostTextHint;

  /// No description provided for @createPostCounter.
  ///
  /// In tr, this message translates to:
  /// **'{count}/{max}'**
  String createPostCounter(int count, int max);

  /// No description provided for @createPostPlaceAdd.
  ///
  /// In tr, this message translates to:
  /// **'Mekan veya işletme ekle'**
  String get createPostPlaceAdd;

  /// No description provided for @createPostPlaceAddHint.
  ///
  /// In tr, this message translates to:
  /// **'Gönderinde nerede olduğunu göster'**
  String get createPostPlaceAddHint;

  /// No description provided for @createPostPlaceRemove.
  ///
  /// In tr, this message translates to:
  /// **'Mekanı kaldır'**
  String get createPostPlaceRemove;

  /// No description provided for @createPostVisibilityTitle.
  ///
  /// In tr, this message translates to:
  /// **'Kimler görebilir?'**
  String get createPostVisibilityTitle;

  /// No description provided for @createPostVisibilityPublic.
  ///
  /// In tr, this message translates to:
  /// **'Herkese görünür'**
  String get createPostVisibilityPublic;

  /// No description provided for @createPostVisibilityNetwork.
  ///
  /// In tr, this message translates to:
  /// **'Networklerim görebilir'**
  String get createPostVisibilityNetwork;

  /// No description provided for @createPostVisibilityPublicHint.
  ///
  /// In tr, this message translates to:
  /// **'Bu gönderi {district} Kent Duvarı\'nda herkesle paylaşılır.'**
  String createPostVisibilityPublicHint(String district);

  /// No description provided for @createPostVisibilityNetworkHint.
  ///
  /// In tr, this message translates to:
  /// **'Bu gönderiyi yalnızca Network bağlantıların görür.'**
  String get createPostVisibilityNetworkHint;

  /// No description provided for @createPostAllowComments.
  ///
  /// In tr, this message translates to:
  /// **'Yorumlara izin ver'**
  String get createPostAllowComments;

  /// No description provided for @createPostSuccess.
  ///
  /// In tr, this message translates to:
  /// **'Gönderin paylaşıldı.'**
  String get createPostSuccess;

  /// No description provided for @createPostDiscardTitle.
  ///
  /// In tr, this message translates to:
  /// **'Gönderi silinsin mi?'**
  String get createPostDiscardTitle;

  /// No description provided for @createPostDiscardBody.
  ///
  /// In tr, this message translates to:
  /// **'Çıkarsan hazırladığın gönderi kaybolur.'**
  String get createPostDiscardBody;

  /// No description provided for @createPostDiscardKeep.
  ///
  /// In tr, this message translates to:
  /// **'Düzenlemeye devam et'**
  String get createPostDiscardKeep;

  /// No description provided for @createPostDiscardConfirm.
  ///
  /// In tr, this message translates to:
  /// **'Sil'**
  String get createPostDiscardConfirm;

  /// No description provided for @placeSheetTitle.
  ///
  /// In tr, this message translates to:
  /// **'Mekan veya işletme bildir'**
  String get placeSheetTitle;

  /// No description provided for @placeSheetSubtitle.
  ///
  /// In tr, this message translates to:
  /// **'{district} içindeki mekanlar'**
  String placeSheetSubtitle(String district);

  /// No description provided for @placeSheetSearchLabel.
  ///
  /// In tr, this message translates to:
  /// **'Mekan adı'**
  String get placeSheetSearchLabel;

  /// No description provided for @placeSheetAddNew.
  ///
  /// In tr, this message translates to:
  /// **'“{name}” mekanını ekle'**
  String placeSheetAddNew(String name);

  /// No description provided for @placeSheetEmpty.
  ///
  /// In tr, this message translates to:
  /// **'Bu ilçede henüz mekan eklenmemiş. Adını yazarak ilk mekanı sen ekle.'**
  String get placeSheetEmpty;

  /// No description provided for @placeSheetNoMatch.
  ///
  /// In tr, this message translates to:
  /// **'Eşleşen mekan yok.'**
  String get placeSheetNoMatch;

  /// No description provided for @placeSheetTooShort.
  ///
  /// In tr, this message translates to:
  /// **'Yeni mekan eklemek için en az 2 karakter yaz.'**
  String get placeSheetTooShort;

  /// No description provided for @placeSheetLoadError.
  ///
  /// In tr, this message translates to:
  /// **'Mekanlar yüklenemedi.'**
  String get placeSheetLoadError;

  /// No description provided for @photoPickDenied.
  ///
  /// In tr, this message translates to:
  /// **'Fotoğraflara erişim izni yok. İzni cihaz ayarlarından verebilirsin.'**
  String get photoPickDenied;

  /// No description provided for @photoPickTooLarge.
  ///
  /// In tr, this message translates to:
  /// **'Fotoğraf çok büyük. En çok 10 MB olabilir.'**
  String get photoPickTooLarge;

  /// No description provided for @photoPickUnknown.
  ///
  /// In tr, this message translates to:
  /// **'Fotoğraf alınamadı. Tekrar dene.'**
  String get photoPickUnknown;

  /// No description provided for @postErrorPhotoTooLarge.
  ///
  /// In tr, this message translates to:
  /// **'Fotoğraf çok büyük. En çok 10 MB olabilir.'**
  String get postErrorPhotoTooLarge;

  /// No description provided for @postErrorPhotoUnsupported.
  ///
  /// In tr, this message translates to:
  /// **'Bu dosya desteklenmiyor. JPEG, PNG ya da WebP bir fotoğraf seç.'**
  String get postErrorPhotoUnsupported;

  /// No description provided for @postErrorPhotoRejected.
  ///
  /// In tr, this message translates to:
  /// **'Fotoğraf yeniden yüklenmeli. Tekrar dene.'**
  String get postErrorPhotoRejected;

  /// No description provided for @postErrorPlaceUnavailable.
  ///
  /// In tr, this message translates to:
  /// **'Seçtiğin mekan artık kullanılamıyor. Başka bir mekan seç.'**
  String get postErrorPlaceUnavailable;

  /// No description provided for @postErrorDistrictRequired.
  ///
  /// In tr, this message translates to:
  /// **'İlçen belirlenemedi. Konumunu güncelleyip tekrar dene.'**
  String get postErrorDistrictRequired;

  /// No description provided for @postErrorNotFound.
  ///
  /// In tr, this message translates to:
  /// **'Gönderi bulunamadı.'**
  String get postErrorNotFound;

  /// No description provided for @postErrorInvalid.
  ///
  /// In tr, this message translates to:
  /// **'Gönderi bilgileri kabul edilmedi. Kontrol edip tekrar dene.'**
  String get postErrorInvalid;

  /// No description provided for @postErrorNetwork.
  ///
  /// In tr, this message translates to:
  /// **'Sunucuya ulaşılamadı. Bağlantını kontrol edip tekrar dene.'**
  String get postErrorNetwork;

  /// No description provided for @postErrorUnknown.
  ///
  /// In tr, this message translates to:
  /// **'Bir şeyler ters gitti. Tekrar dene.'**
  String get postErrorUnknown;

  /// No description provided for @postScreenTitle.
  ///
  /// In tr, this message translates to:
  /// **'Gönderi'**
  String get postScreenTitle;

  /// No description provided for @postNotFoundTitle.
  ///
  /// In tr, this message translates to:
  /// **'Gönderi bulunamadı'**
  String get postNotFoundTitle;

  /// No description provided for @postNotFoundBody.
  ///
  /// In tr, this message translates to:
  /// **'Gönderi kaldırılmış olabilir ya da görme iznin yok.'**
  String get postNotFoundBody;

  /// No description provided for @postLoadError.
  ///
  /// In tr, this message translates to:
  /// **'Gönderi yüklenemedi.'**
  String get postLoadError;

  /// No description provided for @postPhotoDescription.
  ///
  /// In tr, this message translates to:
  /// **'{username} kullanıcısının fotoğrafı'**
  String postPhotoDescription(String username);

  /// No description provided for @postVisibilityNetworkBadge.
  ///
  /// In tr, this message translates to:
  /// **'Yalnızca networklerin görebilir'**
  String get postVisibilityNetworkBadge;

  /// No description provided for @postGridPhoto.
  ///
  /// In tr, this message translates to:
  /// **'Fotoğraf gönderisi'**
  String get postGridPhoto;

  /// No description provided for @postGridText.
  ///
  /// In tr, this message translates to:
  /// **'Metin gönderisi: {text}'**
  String postGridText(String text);

  /// No description provided for @postGridLoadError.
  ///
  /// In tr, this message translates to:
  /// **'Gönderiler yüklenemedi.'**
  String get postGridLoadError;

  /// No description provided for @postGridLoadMore.
  ///
  /// In tr, this message translates to:
  /// **'Daha fazla göster'**
  String get postGridLoadMore;

  /// No description provided for @feedTabCity.
  ///
  /// In tr, this message translates to:
  /// **'Kent Duvarı'**
  String get feedTabCity;

  /// No description provided for @feedTabNetwork.
  ///
  /// In tr, this message translates to:
  /// **'Network'**
  String get feedTabNetwork;

  /// No description provided for @feedCityEmptyTitle.
  ///
  /// In tr, this message translates to:
  /// **'Kent Duvarı henüz boş'**
  String get feedCityEmptyTitle;

  /// No description provided for @feedCityEmptyBody.
  ///
  /// In tr, this message translates to:
  /// **'{district} için ilk gönderiyi sen paylaş.'**
  String feedCityEmptyBody(String district);

  /// No description provided for @feedNetworkEmptyTitle.
  ///
  /// In tr, this message translates to:
  /// **'Network akışın boş'**
  String get feedNetworkEmptyTitle;

  /// No description provided for @feedNetworkEmptyBody.
  ///
  /// In tr, this message translates to:
  /// **'Bağlantı kurduğun kişilerin gönderileri burada görünür.'**
  String get feedNetworkEmptyBody;

  /// No description provided for @feedLoadError.
  ///
  /// In tr, this message translates to:
  /// **'Akış yüklenemedi.'**
  String get feedLoadError;

  /// No description provided for @feedLoadMoreError.
  ///
  /// In tr, this message translates to:
  /// **'Devamı yüklenemedi.'**
  String get feedLoadMoreError;

  /// No description provided for @feedNotifications.
  ///
  /// In tr, this message translates to:
  /// **'Bildirimler'**
  String get feedNotifications;

  /// No description provided for @notificationsEmpty.
  ///
  /// In tr, this message translates to:
  /// **'Yeni bildirim yok'**
  String get notificationsEmpty;

  /// No description provided for @notificationsLoadError.
  ///
  /// In tr, this message translates to:
  /// **'Bildirimler yüklenemedi.'**
  String get notificationsLoadError;

  /// No description provided for @notificationConnectionRequest.
  ///
  /// In tr, this message translates to:
  /// **'sana bağlantı isteği gönderdi.'**
  String get notificationConnectionRequest;

  /// No description provided for @notificationDecline.
  ///
  /// In tr, this message translates to:
  /// **'İsteği reddet'**
  String get notificationDecline;

  /// No description provided for @notificationConnectionAccepted.
  ///
  /// In tr, this message translates to:
  /// **'bağlantı isteğini kabul etti. Artık sınırsız mesajlaşabilirsiniz.'**
  String get notificationConnectionAccepted;

  /// No description provided for @notificationLike.
  ///
  /// In tr, this message translates to:
  /// **'gönderini beğendi.'**
  String get notificationLike;

  /// No description provided for @notificationComment.
  ///
  /// In tr, this message translates to:
  /// **'gönderine yorum yaptı.'**
  String get notificationComment;

  /// No description provided for @notificationCommentPreview.
  ///
  /// In tr, this message translates to:
  /// **'yorum yaptı: \"{text}\"'**
  String notificationCommentPreview(String text);

  /// No description provided for @notificationShare.
  ///
  /// In tr, this message translates to:
  /// **'gönderini paylaştı.'**
  String get notificationShare;

  /// No description provided for @notificationSettings.
  ///
  /// In tr, this message translates to:
  /// **'Bildirim ayarları'**
  String get notificationSettings;

  /// No description provided for @notificationSettingsHint.
  ///
  /// In tr, this message translates to:
  /// **'Kapattığın türler telefonuna bildirim olarak gelmez; bildirim listesinde görünmeye devam eder.'**
  String get notificationSettingsHint;

  /// No description provided for @notificationTopicLikes.
  ///
  /// In tr, this message translates to:
  /// **'Beğeniler'**
  String get notificationTopicLikes;

  /// No description provided for @notificationTopicComments.
  ///
  /// In tr, this message translates to:
  /// **'Yorumlar'**
  String get notificationTopicComments;

  /// No description provided for @notificationTopicShares.
  ///
  /// In tr, this message translates to:
  /// **'Paylaşımlar'**
  String get notificationTopicShares;

  /// No description provided for @notificationTopicConnections.
  ///
  /// In tr, this message translates to:
  /// **'Bağlantı istekleri'**
  String get notificationTopicConnections;

  /// No description provided for @notificationTopicMessages.
  ///
  /// In tr, this message translates to:
  /// **'Mesajlar'**
  String get notificationTopicMessages;

  /// No description provided for @notificationSettingsLoadError.
  ///
  /// In tr, this message translates to:
  /// **'Ayarlar yüklenemedi.'**
  String get notificationSettingsLoadError;

  /// No description provided for @notificationSettingsError.
  ///
  /// In tr, this message translates to:
  /// **'Ayar kaydedilemedi. Tekrar dene.'**
  String get notificationSettingsError;

  /// No description provided for @notificationOthers.
  ///
  /// In tr, this message translates to:
  /// **'ve {count} kişi daha'**
  String notificationOthers(int count);

  /// No description provided for @sheetClose.
  ///
  /// In tr, this message translates to:
  /// **'Kapat'**
  String get sheetClose;

  /// No description provided for @serviceSoon.
  ///
  /// In tr, this message translates to:
  /// **'{service} yakında.'**
  String serviceSoon(String service);

  /// No description provided for @commentsTitle.
  ///
  /// In tr, this message translates to:
  /// **'Yorumlar'**
  String get commentsTitle;

  /// No description provided for @commentsEmptyTitle.
  ///
  /// In tr, this message translates to:
  /// **'Henüz yorum yok'**
  String get commentsEmptyTitle;

  /// No description provided for @commentsEmptyBody.
  ///
  /// In tr, this message translates to:
  /// **'İlk yorumu sen yaz.'**
  String get commentsEmptyBody;

  /// No description provided for @commentsHint.
  ///
  /// In tr, this message translates to:
  /// **'Yorum yaz…'**
  String get commentsHint;

  /// No description provided for @commentsSend.
  ///
  /// In tr, this message translates to:
  /// **'Paylaş'**
  String get commentsSend;

  /// No description provided for @commentsDisabled.
  ///
  /// In tr, this message translates to:
  /// **'Bu gönderide yorumlar kapalı.'**
  String get commentsDisabled;

  /// No description provided for @commentsLoadError.
  ///
  /// In tr, this message translates to:
  /// **'Yorumlar yüklenemedi.'**
  String get commentsLoadError;

  /// No description provided for @commentsLoadMore.
  ///
  /// In tr, this message translates to:
  /// **'Daha fazla yorum'**
  String get commentsLoadMore;

  /// No description provided for @commentDelete.
  ///
  /// In tr, this message translates to:
  /// **'Yorumu sil'**
  String get commentDelete;

  /// No description provided for @shareTitle.
  ///
  /// In tr, this message translates to:
  /// **'Network’e Gönder'**
  String get shareTitle;

  /// No description provided for @shareSubtitle.
  ///
  /// In tr, this message translates to:
  /// **'Bağlantı seçerek gönderiyi ilet'**
  String get shareSubtitle;

  /// No description provided for @shareSend.
  ///
  /// In tr, this message translates to:
  /// **'Gönder'**
  String get shareSend;

  /// No description provided for @shareSent.
  ///
  /// In tr, this message translates to:
  /// **'Gönderildi'**
  String get shareSent;

  /// No description provided for @shareEmptyTitle.
  ///
  /// In tr, this message translates to:
  /// **'Henüz bağlantın yok'**
  String get shareEmptyTitle;

  /// No description provided for @shareEmptyBody.
  ///
  /// In tr, this message translates to:
  /// **'Bağlantı kurduğun kişilere gönderi iletebilirsin.'**
  String get shareEmptyBody;

  /// No description provided for @shareLoadError.
  ///
  /// In tr, this message translates to:
  /// **'Bağlantıların yüklenemedi.'**
  String get shareLoadError;

  /// No description provided for @likeError.
  ///
  /// In tr, this message translates to:
  /// **'Beğeni kaydedilemedi. Tekrar dene.'**
  String get likeError;

  /// No description provided for @connectionError.
  ///
  /// In tr, this message translates to:
  /// **'İşlem tamamlanamadı. Tekrar dene.'**
  String get connectionError;

  /// No description provided for @connectionDisconnectTitle.
  ///
  /// In tr, this message translates to:
  /// **'Bağlantı kaldırılsın mı?'**
  String get connectionDisconnectTitle;

  /// No description provided for @connectionDisconnectBody.
  ///
  /// In tr, this message translates to:
  /// **'{username} ile Network bağlantın sona erer.'**
  String connectionDisconnectBody(String username);

  /// No description provided for @connectionDisconnectConfirm.
  ///
  /// In tr, this message translates to:
  /// **'Kaldır'**
  String get connectionDisconnectConfirm;

  /// No description provided for @connectionCancel.
  ///
  /// In tr, this message translates to:
  /// **'Vazgeç'**
  String get connectionCancel;

  /// No description provided for @connectionListTitle.
  ///
  /// In tr, this message translates to:
  /// **'Network'**
  String get connectionListTitle;

  /// No description provided for @connectionListEmptyTitle.
  ///
  /// In tr, this message translates to:
  /// **'Henüz bağlantı yok'**
  String get connectionListEmptyTitle;

  /// No description provided for @connectionListEmptyOwn.
  ///
  /// In tr, this message translates to:
  /// **'Network isteklerin kabul edildikçe bağlantıların burada görünür.'**
  String get connectionListEmptyOwn;

  /// No description provided for @connectionListEmptyOther.
  ///
  /// In tr, this message translates to:
  /// **'Bu kişinin görebileceğin bir bağlantısı yok.'**
  String get connectionListEmptyOther;

  /// No description provided for @connectionListError.
  ///
  /// In tr, this message translates to:
  /// **'Bağlantılar yüklenemedi.'**
  String get connectionListError;

  /// No description provided for @connectionListRetry.
  ///
  /// In tr, this message translates to:
  /// **'Tekrar dene'**
  String get connectionListRetry;

  /// No description provided for @connectionListRemove.
  ///
  /// In tr, this message translates to:
  /// **'Çıkar'**
  String get connectionListRemove;

  /// No description provided for @connectionListRemoved.
  ///
  /// In tr, this message translates to:
  /// **'{username} Network\'ünden çıkarıldı.'**
  String connectionListRemoved(String username);

  /// No description provided for @profileMoreOptions.
  ///
  /// In tr, this message translates to:
  /// **'Diğer seçenekler'**
  String get profileMoreOptions;

  /// No description provided for @blockUser.
  ///
  /// In tr, this message translates to:
  /// **'Engelle'**
  String get blockUser;

  /// No description provided for @unblockUser.
  ///
  /// In tr, this message translates to:
  /// **'Engeli kaldır'**
  String get unblockUser;

  /// No description provided for @blockConfirmTitle.
  ///
  /// In tr, this message translates to:
  /// **'{username} engellensin mi?'**
  String blockConfirmTitle(String username);

  /// No description provided for @blockConfirmBody.
  ///
  /// In tr, this message translates to:
  /// **'Birbirinizin profilini, gönderilerini ve yorumlarını göremezsiniz. Network bağlantınız varsa sona erer. Karşı tarafa bildirim gitmez.'**
  String get blockConfirmBody;

  /// No description provided for @blockDone.
  ///
  /// In tr, this message translates to:
  /// **'{username} engellendi.'**
  String blockDone(String username);

  /// No description provided for @unblockDone.
  ///
  /// In tr, this message translates to:
  /// **'Engel kaldırıldı.'**
  String get unblockDone;

  /// No description provided for @blockedTitle.
  ///
  /// In tr, this message translates to:
  /// **'Bu kullanıcıyı engelledin'**
  String get blockedTitle;

  /// No description provided for @blockedBody.
  ///
  /// In tr, this message translates to:
  /// **'Engeli kaldırana kadar birbirinizin gönderilerini ve yorumlarını göremezsiniz.'**
  String get blockedBody;

  /// No description provided for @wallFormatPhoto.
  ///
  /// In tr, this message translates to:
  /// **'Fotoğraf'**
  String get wallFormatPhoto;

  /// No description provided for @wallFormatVideo.
  ///
  /// In tr, this message translates to:
  /// **'Video • {duration}'**
  String wallFormatVideo(String duration);

  /// No description provided for @wallFormatText.
  ///
  /// In tr, this message translates to:
  /// **'Metin'**
  String get wallFormatText;

  /// No description provided for @wallCounter.
  ///
  /// In tr, this message translates to:
  /// **'{index}/{total}'**
  String wallCounter(int index, int total);

  /// No description provided for @wallPrevious.
  ///
  /// In tr, this message translates to:
  /// **'Önceki gönderi'**
  String get wallPrevious;

  /// No description provided for @wallNext.
  ///
  /// In tr, this message translates to:
  /// **'Sonraki gönderi'**
  String get wallNext;

  /// No description provided for @postVideoDescription.
  ///
  /// In tr, this message translates to:
  /// **'{username} kullanıcısının videosu'**
  String postVideoDescription(String username);

  /// No description provided for @postVideoError.
  ///
  /// In tr, this message translates to:
  /// **'Video oynatılamadı.'**
  String get postVideoError;

  /// No description provided for @createPostPickVideo.
  ///
  /// In tr, this message translates to:
  /// **'Video seç'**
  String get createPostPickVideo;

  /// No description provided for @createPostPickVideoHint.
  ///
  /// In tr, this message translates to:
  /// **'En fazla 60 saniye ve 100 MB.'**
  String get createPostPickVideoHint;

  /// No description provided for @createPostChangeVideo.
  ///
  /// In tr, this message translates to:
  /// **'Videoyu değiştir'**
  String get createPostChangeVideo;

  /// No description provided for @createPostRemoveVideo.
  ///
  /// In tr, this message translates to:
  /// **'Videoyu kaldır'**
  String get createPostRemoveVideo;

  /// No description provided for @createPostRecordVideo.
  ///
  /// In tr, this message translates to:
  /// **'Video çek'**
  String get createPostRecordVideo;

  /// No description provided for @createPostVideoSelected.
  ///
  /// In tr, this message translates to:
  /// **'Seçilen video'**
  String get createPostVideoSelected;

  /// No description provided for @createPostVideoUploading.
  ///
  /// In tr, this message translates to:
  /// **'Video yükleniyor… %{percent}'**
  String createPostVideoUploading(int percent);

  /// No description provided for @createPostVideoProcessing.
  ///
  /// In tr, this message translates to:
  /// **'Video işleniyor…'**
  String get createPostVideoProcessing;

  /// No description provided for @videoPickTooLarge.
  ///
  /// In tr, this message translates to:
  /// **'Video çok büyük. En çok 100 MB olabilir.'**
  String get videoPickTooLarge;

  /// No description provided for @postErrorVideoTooLarge.
  ///
  /// In tr, this message translates to:
  /// **'Video 100 MB\'den büyük olamaz.'**
  String get postErrorVideoTooLarge;

  /// No description provided for @postErrorVideoTooLong.
  ///
  /// In tr, this message translates to:
  /// **'Video 60 saniyeden uzun olamaz.'**
  String get postErrorVideoTooLong;

  /// No description provided for @postErrorVideoUnsupported.
  ///
  /// In tr, this message translates to:
  /// **'Bu dosya video olarak okunamadı.'**
  String get postErrorVideoUnsupported;

  /// No description provided for @postErrorVideoFailed.
  ///
  /// In tr, this message translates to:
  /// **'Video işlenemedi. Başka bir video dene.'**
  String get postErrorVideoFailed;

  /// No description provided for @postErrorCommentsDisabled.
  ///
  /// In tr, this message translates to:
  /// **'Bu gönderide yorumlar kapalı.'**
  String get postErrorCommentsDisabled;

  /// No description provided for @postErrorShareNotAllowed.
  ///
  /// In tr, this message translates to:
  /// **'Bu gönderi iletilemiyor.'**
  String get postErrorShareNotAllowed;

  /// No description provided for @messagesTitle.
  ///
  /// In tr, this message translates to:
  /// **'Mesajlar'**
  String get messagesTitle;

  /// No description provided for @messagesSearchHint.
  ///
  /// In tr, this message translates to:
  /// **'Sohbetlerde ara'**
  String get messagesSearchHint;

  /// No description provided for @messagesEmptyTitle.
  ///
  /// In tr, this message translates to:
  /// **'Henüz mesajın yok'**
  String get messagesEmptyTitle;

  /// No description provided for @messagesEmptyBody.
  ///
  /// In tr, this message translates to:
  /// **'Bir profildeki Mesaj Gönder düğmesiyle sohbet başlatabilirsin.'**
  String get messagesEmptyBody;

  /// No description provided for @messagesNoMatchTitle.
  ///
  /// In tr, this message translates to:
  /// **'Eşleşen sohbet bulunamadı'**
  String get messagesNoMatchTitle;

  /// No description provided for @messagesNoMatchBody.
  ///
  /// In tr, this message translates to:
  /// **'Farklı bir kullanıcı adı deneyebilirsin.'**
  String get messagesNoMatchBody;

  /// No description provided for @messagesLoadError.
  ///
  /// In tr, this message translates to:
  /// **'Mesajlar yüklenemedi.'**
  String get messagesLoadError;

  /// No description provided for @messagesPreviewMine.
  ///
  /// In tr, this message translates to:
  /// **'Sen: {text}'**
  String messagesPreviewMine(String text);

  /// No description provided for @messagesPreviewPost.
  ///
  /// In tr, this message translates to:
  /// **'Bir gönderi paylaştı'**
  String get messagesPreviewPost;

  /// No description provided for @messagesUnread.
  ///
  /// In tr, this message translates to:
  /// **'{count} okunmamış mesaj'**
  String messagesUnread(int count);

  /// No description provided for @chatToday.
  ///
  /// In tr, this message translates to:
  /// **'BUGÜN'**
  String get chatToday;

  /// No description provided for @chatYesterday.
  ///
  /// In tr, this message translates to:
  /// **'Dün'**
  String get chatYesterday;

  /// No description provided for @chatInputHint.
  ///
  /// In tr, this message translates to:
  /// **'Mesaj yaz…'**
  String get chatInputHint;

  /// No description provided for @chatSend.
  ///
  /// In tr, this message translates to:
  /// **'Gönder'**
  String get chatSend;

  /// No description provided for @chatEmptyTitle.
  ///
  /// In tr, this message translates to:
  /// **'Sohbeti başlat'**
  String get chatEmptyTitle;

  /// No description provided for @chatEmptyBody.
  ///
  /// In tr, this message translates to:
  /// **'{username} ile henüz mesajlaşmadınız.'**
  String chatEmptyBody(String username);

  /// No description provided for @chatLoadError.
  ///
  /// In tr, this message translates to:
  /// **'Sohbet yüklenemedi.'**
  String get chatLoadError;

  /// No description provided for @chatOptions.
  ///
  /// In tr, this message translates to:
  /// **'Sohbet seçenekleri'**
  String get chatOptions;

  /// No description provided for @chatViewProfile.
  ///
  /// In tr, this message translates to:
  /// **'Profili gör'**
  String get chatViewProfile;

  /// No description provided for @chatDelete.
  ///
  /// In tr, this message translates to:
  /// **'Sohbeti sil'**
  String get chatDelete;

  /// No description provided for @chatDeleteTitle.
  ///
  /// In tr, this message translates to:
  /// **'Sohbet silinsin mi?'**
  String get chatDeleteTitle;

  /// No description provided for @chatDeleteBody.
  ///
  /// In tr, this message translates to:
  /// **'Sohbet yalnızca senin tarafında silinir. {username} mesajları görmeye devam eder.'**
  String chatDeleteBody(String username);

  /// No description provided for @chatDeleted.
  ///
  /// In tr, this message translates to:
  /// **'Sohbet silindi.'**
  String get chatDeleted;

  /// No description provided for @chatSharedPost.
  ///
  /// In tr, this message translates to:
  /// **'Paylaşılan gönderi'**
  String get chatSharedPost;

  /// No description provided for @chatSharedPostGone.
  ///
  /// In tr, this message translates to:
  /// **'Bu gönderi artık görüntülenemiyor.'**
  String get chatSharedPostGone;

  /// No description provided for @chatAwaitingAcceptance.
  ///
  /// In tr, this message translates to:
  /// **'{username} mesajını kabul edince yazmaya devam edebilirsin.'**
  String chatAwaitingAcceptance(String username);

  /// No description provided for @chatCannotSend.
  ///
  /// In tr, this message translates to:
  /// **'Bu sohbete şu anda mesaj gönderemezsin.'**
  String get chatCannotSend;

  /// No description provided for @chatErrorNotAllowed.
  ///
  /// In tr, this message translates to:
  /// **'Bu kişiye mesaj gönderemezsin.'**
  String get chatErrorNotAllowed;

  /// No description provided for @chatErrorRequestPending.
  ///
  /// In tr, this message translates to:
  /// **'İlk mesajın kabul edilmeden yenisini gönderemezsin.'**
  String get chatErrorRequestPending;

  /// No description provided for @chatErrorNotFound.
  ///
  /// In tr, this message translates to:
  /// **'Bu sohbet artık yok.'**
  String get chatErrorNotFound;

  /// No description provided for @chatErrorNetwork.
  ///
  /// In tr, this message translates to:
  /// **'Bağlantı kurulamadı. İnternetini kontrol edip tekrar dene.'**
  String get chatErrorNetwork;

  /// No description provided for @chatErrorUnknown.
  ///
  /// In tr, this message translates to:
  /// **'Mesaj gönderilemedi. Tekrar dene.'**
  String get chatErrorUnknown;

  /// No description provided for @profileMessage.
  ///
  /// In tr, this message translates to:
  /// **'Mesaj Gönder'**
  String get profileMessage;

  /// No description provided for @messagesPreviewPhoto.
  ///
  /// In tr, this message translates to:
  /// **'Fotoğraf'**
  String get messagesPreviewPhoto;

  /// No description provided for @messagesPreviewVideo.
  ///
  /// In tr, this message translates to:
  /// **'Video'**
  String get messagesPreviewVideo;

  /// No description provided for @messagesRequests.
  ///
  /// In tr, this message translates to:
  /// **'Mesaj istekleri'**
  String get messagesRequests;

  /// No description provided for @messagesRequestsCount.
  ///
  /// In tr, this message translates to:
  /// **'{count} istek'**
  String messagesRequestsCount(int count);

  /// No description provided for @requestsEmptyTitle.
  ///
  /// In tr, this message translates to:
  /// **'Bekleyen istek yok'**
  String get requestsEmptyTitle;

  /// No description provided for @requestsEmptyBody.
  ///
  /// In tr, this message translates to:
  /// **'Bağlantın olmayan kişilerin mesajları önce buraya düşer.'**
  String get requestsEmptyBody;

  /// No description provided for @requestsHint.
  ///
  /// In tr, this message translates to:
  /// **'Bir isteği kabul edersen sohbet mesajlarına taşınır. Bağlantı kurulmaz.'**
  String get requestsHint;

  /// No description provided for @chatRequestNotice.
  ///
  /// In tr, this message translates to:
  /// **'{username} sana mesaj göndermek istiyor. Kabul edene kadar yalnızca bir mesaj gönderebilir.'**
  String chatRequestNotice(String username);

  /// No description provided for @chatAccept.
  ///
  /// In tr, this message translates to:
  /// **'Kabul et'**
  String get chatAccept;

  /// No description provided for @chatRequestDelete.
  ///
  /// In tr, this message translates to:
  /// **'Sil'**
  String get chatRequestDelete;

  /// No description provided for @chatAccepted.
  ///
  /// In tr, this message translates to:
  /// **'İstek kabul edildi.'**
  String get chatAccepted;

  /// No description provided for @chatAttach.
  ///
  /// In tr, this message translates to:
  /// **'Fotoğraf ya da video gönder'**
  String get chatAttach;

  /// No description provided for @chatAttachTitle.
  ///
  /// In tr, this message translates to:
  /// **'Medya gönder'**
  String get chatAttachTitle;

  /// No description provided for @chatAttachPhoto.
  ///
  /// In tr, this message translates to:
  /// **'Fotoğraf seç'**
  String get chatAttachPhoto;

  /// No description provided for @chatAttachVideo.
  ///
  /// In tr, this message translates to:
  /// **'Video seç'**
  String get chatAttachVideo;

  /// No description provided for @chatAttachCamera.
  ///
  /// In tr, this message translates to:
  /// **'Fotoğraf çek'**
  String get chatAttachCamera;

  /// No description provided for @chatViewOnce.
  ///
  /// In tr, this message translates to:
  /// **'Tek gösterimlik gönder'**
  String get chatViewOnce;

  /// No description provided for @chatViewOnceHint.
  ///
  /// In tr, this message translates to:
  /// **'Karşı taraf yalnızca bir kez açabilir; sonra silinir.'**
  String get chatViewOnceHint;

  /// No description provided for @chatViewOncePhoto.
  ///
  /// In tr, this message translates to:
  /// **'Tek gösterimlik fotoğraf'**
  String get chatViewOncePhoto;

  /// No description provided for @chatViewOnceVideo.
  ///
  /// In tr, this message translates to:
  /// **'Tek gösterimlik video'**
  String get chatViewOnceVideo;

  /// No description provided for @chatViewOnceOpen.
  ///
  /// In tr, this message translates to:
  /// **'Görmek için dokun'**
  String get chatViewOnceOpen;

  /// No description provided for @chatViewOnceOpened.
  ///
  /// In tr, this message translates to:
  /// **'Açıldı'**
  String get chatViewOnceOpened;

  /// No description provided for @chatViewOnceSent.
  ///
  /// In tr, this message translates to:
  /// **'Gönderildi'**
  String get chatViewOnceSent;

  /// No description provided for @chatMediaSending.
  ///
  /// In tr, this message translates to:
  /// **'Gönderiliyor…'**
  String get chatMediaSending;

  /// No description provided for @chatMediaError.
  ///
  /// In tr, this message translates to:
  /// **'Medya gönderilemedi. Tekrar dene.'**
  String get chatMediaError;

  /// No description provided for @chatMediaOpenError.
  ///
  /// In tr, this message translates to:
  /// **'Medya açılamadı.'**
  String get chatMediaOpenError;

  /// No description provided for @chatMediaClose.
  ///
  /// In tr, this message translates to:
  /// **'Kapat'**
  String get chatMediaClose;

  /// No description provided for @chatErrorAlreadyOpened.
  ///
  /// In tr, this message translates to:
  /// **'Bu mesaj daha önce açıldı.'**
  String get chatErrorAlreadyOpened;

  /// No description provided for @presenceOnline.
  ///
  /// In tr, this message translates to:
  /// **'Çevrimiçi'**
  String get presenceOnline;

  /// No description provided for @presenceActiveTitle.
  ///
  /// In tr, this message translates to:
  /// **'Aktif Networkler'**
  String get presenceActiveTitle;

  /// No description provided for @presenceSettings.
  ///
  /// In tr, this message translates to:
  /// **'Mesaj ayarları'**
  String get presenceSettings;

  /// No description provided for @presenceShow.
  ///
  /// In tr, this message translates to:
  /// **'Çevrimiçi durumumu göster'**
  String get presenceShow;

  /// No description provided for @presenceShowHint.
  ///
  /// In tr, this message translates to:
  /// **'Kapatırsan bağlantıların seni çevrimiçi görmez, sen de onların durumunu göremezsin.'**
  String get presenceShowHint;

  /// No description provided for @presenceError.
  ///
  /// In tr, this message translates to:
  /// **'Ayar kaydedilemedi. Tekrar dene.'**
  String get presenceError;

  /// No description provided for @storyRailLabel.
  ///
  /// In tr, this message translates to:
  /// **'Hikayeler'**
  String get storyRailLabel;

  /// No description provided for @storyAdd.
  ///
  /// In tr, this message translates to:
  /// **'Ekle'**
  String get storyAdd;

  /// No description provided for @storyMine.
  ///
  /// In tr, this message translates to:
  /// **'Hikayen'**
  String get storyMine;

  /// No description provided for @storyOf.
  ///
  /// In tr, this message translates to:
  /// **'{username} hikayesi'**
  String storyOf(String username);

  /// No description provided for @storyCreateTitle.
  ///
  /// In tr, this message translates to:
  /// **'Yeni hikaye'**
  String get storyCreateTitle;

  /// No description provided for @storyCreatePickTitle.
  ///
  /// In tr, this message translates to:
  /// **'Fotoğraf ya da video seç'**
  String get storyCreatePickTitle;

  /// No description provided for @storyCreatePickHint.
  ///
  /// In tr, this message translates to:
  /// **'Hikayen 24 saat boyunca görünür.'**
  String get storyCreatePickHint;

  /// No description provided for @storyCreatePhoto.
  ///
  /// In tr, this message translates to:
  /// **'Fotoğraf'**
  String get storyCreatePhoto;

  /// No description provided for @storyCreateVideo.
  ///
  /// In tr, this message translates to:
  /// **'Video'**
  String get storyCreateVideo;

  /// No description provided for @storyCreateRemoveMedia.
  ///
  /// In tr, this message translates to:
  /// **'Seçimi kaldır'**
  String get storyCreateRemoveMedia;

  /// No description provided for @storyCreatePlaceHint.
  ///
  /// In tr, this message translates to:
  /// **'Hikayende nerede olduğunu göster'**
  String get storyCreatePlaceHint;

  /// No description provided for @storyVisibilityPublicHint.
  ///
  /// In tr, this message translates to:
  /// **'Bu hikaye {district} ilçesindeki herkese 24 saat görünür.'**
  String storyVisibilityPublicHint(String district);

  /// No description provided for @storyVisibilityNetworkHint.
  ///
  /// In tr, this message translates to:
  /// **'Bu hikayeyi yalnızca Network bağlantıların 24 saat görür.'**
  String get storyVisibilityNetworkHint;

  /// No description provided for @storyCreateSubmit.
  ///
  /// In tr, this message translates to:
  /// **'Hikayeyi Paylaş'**
  String get storyCreateSubmit;

  /// No description provided for @storyCreateSuccess.
  ///
  /// In tr, this message translates to:
  /// **'Hikayen paylaşıldı.'**
  String get storyCreateSuccess;

  /// No description provided for @storyDiscardTitle.
  ///
  /// In tr, this message translates to:
  /// **'Hikaye silinsin mi?'**
  String get storyDiscardTitle;

  /// No description provided for @storyDiscardBody.
  ///
  /// In tr, this message translates to:
  /// **'Çıkarsan hazırladığın hikaye kaybolur.'**
  String get storyDiscardBody;

  /// No description provided for @storyClose.
  ///
  /// In tr, this message translates to:
  /// **'Kapat'**
  String get storyClose;

  /// No description provided for @storySoundOn.
  ///
  /// In tr, this message translates to:
  /// **'Sesi aç'**
  String get storySoundOn;

  /// No description provided for @storySoundOff.
  ///
  /// In tr, this message translates to:
  /// **'Sesi kapat'**
  String get storySoundOff;

  /// No description provided for @storyPrevious.
  ///
  /// In tr, this message translates to:
  /// **'Önceki hikaye'**
  String get storyPrevious;

  /// No description provided for @storyNext.
  ///
  /// In tr, this message translates to:
  /// **'Sonraki hikaye'**
  String get storyNext;

  /// No description provided for @storyPosition.
  ///
  /// In tr, this message translates to:
  /// **'Hikaye {current} / {total}'**
  String storyPosition(int current, int total);

  /// No description provided for @storyDelete.
  ///
  /// In tr, this message translates to:
  /// **'Hikayeyi sil'**
  String get storyDelete;

  /// No description provided for @storyDeleteTitle.
  ///
  /// In tr, this message translates to:
  /// **'Hikaye silinsin mi?'**
  String get storyDeleteTitle;

  /// No description provided for @storyDeleteBody.
  ///
  /// In tr, this message translates to:
  /// **'Bu hikaye herkes için kaldırılır.'**
  String get storyDeleteBody;

  /// No description provided for @storyDeleteConfirm.
  ///
  /// In tr, this message translates to:
  /// **'Sil'**
  String get storyDeleteConfirm;

  /// No description provided for @storyDeleteCancel.
  ///
  /// In tr, this message translates to:
  /// **'Vazgeç'**
  String get storyDeleteCancel;

  /// No description provided for @storyDeleteError.
  ///
  /// In tr, this message translates to:
  /// **'Hikaye silinemedi. Tekrar dene.'**
  String get storyDeleteError;

  /// No description provided for @storyVideoError.
  ///
  /// In tr, this message translates to:
  /// **'Video oynatılamadı.'**
  String get storyVideoError;

  /// No description provided for @storyReplyHint.
  ///
  /// In tr, this message translates to:
  /// **'Hikayeye yanıt ver'**
  String get storyReplyHint;

  /// No description provided for @storyReplySend.
  ///
  /// In tr, this message translates to:
  /// **'Gönder'**
  String get storyReplySend;

  /// No description provided for @storyHeart.
  ///
  /// In tr, this message translates to:
  /// **'Kalp gönder'**
  String get storyHeart;

  /// No description provided for @storyReplySent.
  ///
  /// In tr, this message translates to:
  /// **'Yanıtın gönderildi.'**
  String get storyReplySent;

  /// No description provided for @storyHeartSent.
  ///
  /// In tr, this message translates to:
  /// **'Kalp gönderildi.'**
  String get storyHeartSent;

  /// No description provided for @storyGone.
  ///
  /// In tr, this message translates to:
  /// **'Bu hikaye artık yok.'**
  String get storyGone;

  /// No description provided for @storyViewers.
  ///
  /// In tr, this message translates to:
  /// **'Görenler'**
  String get storyViewers;

  /// No description provided for @storyViewCount.
  ///
  /// In tr, this message translates to:
  /// **'{count} görüntüleme'**
  String storyViewCount(int count);

  /// No description provided for @storyViewersEmpty.
  ///
  /// In tr, this message translates to:
  /// **'Henüz kimse görmedi.'**
  String get storyViewersEmpty;

  /// No description provided for @storyViewersError.
  ///
  /// In tr, this message translates to:
  /// **'Görenler yüklenemedi.'**
  String get storyViewersError;

  /// No description provided for @storyViewersMore.
  ///
  /// In tr, this message translates to:
  /// **'Daha fazla göster'**
  String get storyViewersMore;

  /// No description provided for @storyArchiveAdd.
  ///
  /// In tr, this message translates to:
  /// **'Arşive ekle'**
  String get storyArchiveAdd;

  /// No description provided for @storyArchiveRemove.
  ///
  /// In tr, this message translates to:
  /// **'Arşivden çıkar'**
  String get storyArchiveRemove;

  /// No description provided for @storyArchiveAdded.
  ///
  /// In tr, this message translates to:
  /// **'Hikaye arşive eklendi.'**
  String get storyArchiveAdded;

  /// No description provided for @storyArchiveAddedFull.
  ///
  /// In tr, this message translates to:
  /// **'Hikaye arşive eklendi. Arşiv dolu olduğu için en eski hikaye çıkarıldı.'**
  String get storyArchiveAddedFull;

  /// No description provided for @storyArchiveRemoved.
  ///
  /// In tr, this message translates to:
  /// **'Hikaye arşivden çıkarıldı.'**
  String get storyArchiveRemoved;

  /// No description provided for @storyArchiveError.
  ///
  /// In tr, this message translates to:
  /// **'Arşiv güncellenemedi. Tekrar dene.'**
  String get storyArchiveError;

  /// No description provided for @storyArchiveRemoveTitle.
  ///
  /// In tr, this message translates to:
  /// **'Arşivden çıkarılsın mı?'**
  String get storyArchiveRemoveTitle;

  /// No description provided for @storyArchiveRemoveBody.
  ///
  /// In tr, this message translates to:
  /// **'Bu hikayenin 24 saati doldu. Arşivden çıkarırsan kalıcı olarak silinir.'**
  String get storyArchiveRemoveBody;

  /// No description provided for @storyArchiveRemoveConfirm.
  ///
  /// In tr, this message translates to:
  /// **'Çıkar'**
  String get storyArchiveRemoveConfirm;

  /// No description provided for @profileStoriesTabs.
  ///
  /// In tr, this message translates to:
  /// **'Hikaye sekmeleri'**
  String get profileStoriesTabs;

  /// No description provided for @profileStoriesRecent.
  ///
  /// In tr, this message translates to:
  /// **'Son Hikayeler'**
  String get profileStoriesRecent;

  /// No description provided for @profileStoriesArchive.
  ///
  /// In tr, this message translates to:
  /// **'Hikaye Arşivi'**
  String get profileStoriesArchive;

  /// No description provided for @profileStoriesNew.
  ///
  /// In tr, this message translates to:
  /// **'Yeni'**
  String get profileStoriesNew;

  /// No description provided for @profileStoriesNewLabel.
  ///
  /// In tr, this message translates to:
  /// **'Yeni hikaye ekle'**
  String get profileStoriesNewLabel;

  /// No description provided for @profileStoriesCount.
  ///
  /// In tr, this message translates to:
  /// **'{count}/{limit}'**
  String profileStoriesCount(int count, int limit);

  /// No description provided for @profileStoriesRecentEmpty.
  ///
  /// In tr, this message translates to:
  /// **'Son 24 saatte hikaye paylaşmadın.'**
  String get profileStoriesRecentEmpty;

  /// No description provided for @profileStoriesArchiveEmpty.
  ///
  /// In tr, this message translates to:
  /// **'Arşivin boş. Bir hikayeni açıp arşive ekleyebilirsin.'**
  String get profileStoriesArchiveEmpty;

  /// No description provided for @profileStoriesArchiveHint.
  ///
  /// In tr, this message translates to:
  /// **'Arşivini yalnızca sen görürsün.'**
  String get profileStoriesArchiveHint;

  /// No description provided for @profileStoriesArchiveError.
  ///
  /// In tr, this message translates to:
  /// **'Arşiv yüklenemedi.'**
  String get profileStoriesArchiveError;

  /// No description provided for @profileStoryItem.
  ///
  /// In tr, this message translates to:
  /// **'Hikaye {index}'**
  String profileStoryItem(int index);

  /// No description provided for @profileStoryArchived.
  ///
  /// In tr, this message translates to:
  /// **'Arşivdeki hikaye {index}'**
  String profileStoryArchived(int index);

  /// No description provided for @chatStoryReplyMine.
  ///
  /// In tr, this message translates to:
  /// **'Hikayesine yanıt verdin'**
  String get chatStoryReplyMine;

  /// No description provided for @chatStoryReplyTheirs.
  ///
  /// In tr, this message translates to:
  /// **'Hikayene yanıt verdi'**
  String get chatStoryReplyTheirs;

  /// No description provided for @chatStoryOpen.
  ///
  /// In tr, this message translates to:
  /// **'Hikayeyi aç'**
  String get chatStoryOpen;

  /// No description provided for @messagesPreviewStory.
  ///
  /// In tr, this message translates to:
  /// **'Hikayeye yanıt: {text}'**
  String messagesPreviewStory(String text);

  /// No description provided for @searchOpen.
  ///
  /// In tr, this message translates to:
  /// **'Ara'**
  String get searchOpen;

  /// No description provided for @searchHint.
  ///
  /// In tr, this message translates to:
  /// **'Kişi, mekan veya gönderi ara'**
  String get searchHint;

  /// No description provided for @searchClear.
  ///
  /// In tr, this message translates to:
  /// **'Aramayı temizle'**
  String get searchClear;

  /// No description provided for @searchKinds.
  ///
  /// In tr, this message translates to:
  /// **'Sonuç türü'**
  String get searchKinds;

  /// No description provided for @searchKindAll.
  ///
  /// In tr, this message translates to:
  /// **'Tümü'**
  String get searchKindAll;

  /// No description provided for @searchKindPeople.
  ///
  /// In tr, this message translates to:
  /// **'Kişiler'**
  String get searchKindPeople;

  /// No description provided for @searchKindPlaces.
  ///
  /// In tr, this message translates to:
  /// **'Mekanlar'**
  String get searchKindPlaces;

  /// No description provided for @searchKindPosts.
  ///
  /// In tr, this message translates to:
  /// **'Gönderiler'**
  String get searchKindPosts;

  /// No description provided for @searchGuideTitle.
  ///
  /// In tr, this message translates to:
  /// **'{district} içinde ara'**
  String searchGuideTitle(String district);

  /// No description provided for @searchGuideBody.
  ///
  /// In tr, this message translates to:
  /// **'Bir isim, kullanıcı adı, mekan ya da gönderide geçen bir kelime yaz. Sonuçlar yalnızca bulunduğun ilçeden gelir.'**
  String get searchGuideBody;

  /// No description provided for @searchEmptyTitle.
  ///
  /// In tr, this message translates to:
  /// **'Sonuç bulunamadı'**
  String get searchEmptyTitle;

  /// No description provided for @searchEmptyBody.
  ///
  /// In tr, this message translates to:
  /// **'Farklı bir kişi, mekan veya anahtar kelime deneyebilirsin.'**
  String get searchEmptyBody;

  /// No description provided for @searchError.
  ///
  /// In tr, this message translates to:
  /// **'Arama yapılamadı. Bağlantını kontrol edip tekrar dene.'**
  String get searchError;

  /// No description provided for @searchUnavailable.
  ///
  /// In tr, this message translates to:
  /// **'Arama şu an kullanılamıyor. Biraz sonra tekrar dene.'**
  String get searchUnavailable;

  /// No description provided for @searchDistrictRequired.
  ///
  /// In tr, this message translates to:
  /// **'Arama yapmak için önce ilçeni seçmelisin.'**
  String get searchDistrictRequired;

  /// No description provided for @searchResultCount.
  ///
  /// In tr, this message translates to:
  /// **'{count} sonuç'**
  String searchResultCount(int count);

  /// No description provided for @searchSeeAll.
  ///
  /// In tr, this message translates to:
  /// **'Tümünü gör'**
  String get searchSeeAll;

  /// No description provided for @searchLoadMore.
  ///
  /// In tr, this message translates to:
  /// **'Daha fazla göster'**
  String get searchLoadMore;

  /// No description provided for @searchLoadMoreError.
  ///
  /// In tr, this message translates to:
  /// **'Devamı yüklenemedi.'**
  String get searchLoadMoreError;

  /// No description provided for @searchPlaceMeta.
  ///
  /// In tr, this message translates to:
  /// **'{district} · {count} gönderi'**
  String searchPlaceMeta(String district, int count);

  /// No description provided for @placeTitle.
  ///
  /// In tr, this message translates to:
  /// **'Mekan'**
  String get placeTitle;

  /// No description provided for @placePostCount.
  ///
  /// In tr, this message translates to:
  /// **'{count} gönderi'**
  String placePostCount(int count);

  /// No description provided for @placeLocation.
  ///
  /// In tr, this message translates to:
  /// **'{district}, {province}'**
  String placeLocation(String district, String province);

  /// No description provided for @placeEmptyTitle.
  ///
  /// In tr, this message translates to:
  /// **'Henüz gönderi yok'**
  String get placeEmptyTitle;

  /// No description provided for @placeEmptyBody.
  ///
  /// In tr, this message translates to:
  /// **'Bu mekanda paylaşılan gönderiler burada görünür.'**
  String get placeEmptyBody;

  /// No description provided for @placeMissingTitle.
  ///
  /// In tr, this message translates to:
  /// **'Mekan bulunamadı'**
  String get placeMissingTitle;

  /// No description provided for @placeMissingBody.
  ///
  /// In tr, this message translates to:
  /// **'Bu mekan kaldırılmış ya da başka bir ilçede olabilir.'**
  String get placeMissingBody;

  /// No description provided for @placeLoadError.
  ///
  /// In tr, this message translates to:
  /// **'Mekan yüklenemedi.'**
  String get placeLoadError;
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
