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

  @override
  String get healthOpenComponentGallery => 'Bileşen galerisi';

  @override
  String get connectionConnect => 'Network';

  @override
  String get connectionRequestSent => 'İstek gönderildi';

  @override
  String get connectionAccept => 'Kabul et';

  @override
  String get connectionDisconnect => 'UnNetwork';

  @override
  String get avatarAddStory => 'Hikayene ekle';

  @override
  String avatarOf(String name) {
    return '$name profil fotoğrafı';
  }

  @override
  String get postLike => 'Beğen';

  @override
  String get postUnlike => 'Beğeniyi geri al';

  @override
  String get postComment => 'Yorum yap';

  @override
  String get postShare => 'Paylaş';

  @override
  String get postOptions => 'Gönderi seçenekleri';

  @override
  String postViewAllComments(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count yorumun tümünü gör',
      one: '1 yorumu gör',
    );
    return '$_temp0';
  }

  @override
  String get postPlayVideo => 'Videoyu oynat';

  @override
  String get postMuteVideo => 'Sesi kapat';

  @override
  String get postUnmuteVideo => 'Sesi aç';

  @override
  String get navHome => 'Anasayfa';

  @override
  String get navCityWall => 'Kent Duvarı';

  @override
  String get navMecraa => 'Mecraa Servisleri';

  @override
  String get navMessages => 'Mesajlar';

  @override
  String get navProfile => 'Profil';

  @override
  String get servicesTitle => 'Mecraa Servisleri';

  @override
  String get servicesClose => 'Menüyü kapat';

  @override
  String get servicesComingSoon => 'Yakında';

  @override
  String get serviceFood => 'Yemek';

  @override
  String get serviceShops => 'Esnaf';

  @override
  String get serviceFlowers => 'Çiçek';

  @override
  String get serviceRealEstate => 'Emlak';

  @override
  String get serviceAutomotive => 'Otomotiv';

  @override
  String get serviceCourier => 'Kurye';

  @override
  String get serviceAppointments => 'Randevu';

  @override
  String get serviceLodging => 'Konaklama';

  @override
  String get serviceTaxi => 'Taksi';

  @override
  String get serviceCareers => 'Kariyer';

  @override
  String get serviceMarketplace => 'Al/Sat';

  @override
  String get galleryTitle => 'Bileşen galerisi';

  @override
  String get galleryAvatars => 'Kart avatar';

  @override
  String get galleryIconButtons => 'Simge düğmeleri';

  @override
  String get galleryConnection => 'Bağlantı düğmesi';

  @override
  String get galleryPosts => 'Gönderi kartı';

  @override
  String get galleryServices => 'Servis çekmecesi';

  @override
  String get galleryOpenServices => 'Çekmeceyi aç';

  @override
  String get gallerySampleDistrict => 'Kadıköy, İstanbul';

  @override
  String get gallerySamplePlaceOne => 'Montag Coffee, Moda';

  @override
  String get gallerySamplePlaceTwo => 'Yeldeğirmeni, Kadıköy';

  @override
  String get gallerySampleCaptionPhoto =>
      'Pazar sabahı soğuk demleme ve sade bir masa. #moda #kahve';

  @override
  String get gallerySampleCaptionVideo =>
      'Moda sahilinde gün batımı, martılar ve vapur sesi. #kadıköy';

  @override
  String get gallerySampleCaptionText =>
      'Bu akşam Yeldeğirmeni\'nde açık hava sineması var, gelen olur mu?';

  @override
  String gallerySampleTimeHours(int hours) {
    return '$hours SA';
  }

  @override
  String get gallerySampleNotifications => 'Bildirimler';

  @override
  String get gallerySampleSearch => 'Ara';

  @override
  String get gallerySampleCreate => 'Oluştur';

  @override
  String get authPhoneTitle => 'Telefon numaranla devam et';

  @override
  String get authPhoneBody =>
      'Numarana SMS ile 6 haneli bir doğrulama kodu göndereceğiz. Hesabın yoksa otomatik oluşturulur.';

  @override
  String get authPhoneLabel => 'Telefon numarası';

  @override
  String get authPhoneHint => '5XX XXX XX XX';

  @override
  String get authPhoneInvalid => 'Geçerli bir cep telefonu numarası gir.';

  @override
  String get authSendCode => 'Kod gönder';

  @override
  String get authCodeTitle => 'Doğrulama kodunu gir';

  @override
  String authCodeBody(String phone) {
    return '$phone numarasına gönderdiğimiz 6 haneli kodu gir.';
  }

  @override
  String get authCodeLabel => 'Doğrulama kodu';

  @override
  String get authVerify => 'Doğrula';

  @override
  String get authResend => 'Kodu yeniden gönder';

  @override
  String authResendIn(String time) {
    return 'Yeniden gönder ($time)';
  }

  @override
  String get authChangeNumber => 'Numarayı değiştir';

  @override
  String get authCodeSent => 'Yeni kod gönderildi.';

  @override
  String authErrorCodeInvalid(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Kod hatalı. $count deneme hakkın kaldı.',
      zero: 'Kod hatalı.',
    );
    return '$_temp0';
  }

  @override
  String get authErrorCodeExpired => 'Kodun süresi doldu. Yeni bir kod iste.';

  @override
  String get authErrorAttempts =>
      'Çok fazla hatalı deneme yapıldı. Yeni bir kod iste.';

  @override
  String get authErrorResendTooSoon =>
      'Az önce bir kod gönderildi. Biraz bekleyip tekrar dene.';

  @override
  String get authErrorRateLimited =>
      'Bu numara için çok fazla kod istendi. Daha sonra tekrar dene.';

  @override
  String get authErrorSms => 'SMS gönderilemedi. Biraz sonra tekrar dene.';

  @override
  String get authErrorSuspended => 'Bu hesap askıya alınmış.';

  @override
  String get authErrorNetwork =>
      'Sunucuya ulaşılamadı. Bağlantını kontrol edip tekrar dene.';

  @override
  String get authErrorUnknown => 'Bir şeyler ters gitti. Tekrar dene.';

  @override
  String get authLogout => 'Çıkış yap';

  @override
  String authSignedInAs(String phone) {
    return 'Oturum: $phone';
  }
}
