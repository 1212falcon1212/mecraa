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
  String get authLoginTitle => 'Mecraa\'ya giriş yap';

  @override
  String get authLoginBody =>
      'Telefon numaran, kullanıcı adın ya da e-posta adresinle giriş yap.';

  @override
  String get authIdentifierLabel => 'Telefon, kullanıcı adı ya da e-posta';

  @override
  String get authIdentifierRequired =>
      'Telefon numaranı, kullanıcı adını ya da e-posta adresini gir.';

  @override
  String get authPasswordLabel => 'Şifre';

  @override
  String get authPasswordRequired => 'Şifreni gir.';

  @override
  String get authPasswordHelper => 'En az 8 karakter.';

  @override
  String get authPasswordTooShort => 'Şifre en az 8 karakter olmalı.';

  @override
  String get authShowPassword => 'Şifreyi göster';

  @override
  String get authHidePassword => 'Şifreyi gizle';

  @override
  String get authLoginSubmit => 'Giriş yap';

  @override
  String get authForgotPassword => 'Şifremi unuttum';

  @override
  String get authNoAccount => 'Hesabın yok mu?';

  @override
  String get authSignUp => 'Kaydol';

  @override
  String get authHaveAccount => 'Zaten hesabın var mı?';

  @override
  String get authPhoneTitle => 'Hesap oluştur';

  @override
  String get authPhoneBody =>
      'Numarana SMS ile 6 haneli bir doğrulama kodu göndereceğiz.';

  @override
  String get authResetTitle => 'Şifreni yenile';

  @override
  String get authResetBody =>
      'Hesabının telefon numarasını gir. SMS ile 6 haneli bir kod göndereceğiz.';

  @override
  String get authResetCodeTitle => 'Yeni şifreni belirle';

  @override
  String authResetCodeBody(String phone) {
    return '$phone numarasına gönderdiğimiz kodu gir ve yeni şifreni yaz.';
  }

  @override
  String get authNewPasswordLabel => 'Yeni şifre';

  @override
  String get authResetSubmit => 'Şifreyi yenile';

  @override
  String get authErrorCredentials =>
      'Bilgiler hatalı. Kontrol edip tekrar dene.';

  @override
  String authErrorLocked(int minutes) {
    return 'Çok fazla hatalı deneme yapıldı. $minutes dakika sonra tekrar dene.';
  }

  @override
  String get authErrorPhoneRegistered =>
      'Bu numarayla bir hesap var. Giriş yap ya da şifreni yenile.';

  @override
  String get authErrorAccountNotFound => 'Bu numarayla kayıtlı bir hesap yok.';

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

  @override
  String get locationTitle => 'Hangi ilçedesin?';

  @override
  String get locationBody =>
      'Kent Duvarı bulunduğun ilçeye göre çalışır. Konumunu yalnızca ilçeni bulmak için kullanırız; tam konumun saklanmaz.';

  @override
  String get locationUse => 'Konumumu kullan';

  @override
  String get locationPickManually => 'İlçemi kendim seçeyim';

  @override
  String get locationFinding => 'İlçen bulunuyor…';

  @override
  String locationFoundTitle(String district) {
    return 'İlçen: $district';
  }

  @override
  String locationFoundBody(String district, String province) {
    return '$district, $province. Kent Duvarı\'nda bu ilçenin gönderilerini göreceksin.';
  }

  @override
  String get locationContinue => 'Devam et';

  @override
  String get locationRetry => 'Tekrar dene';

  @override
  String get locationOpenSettings => 'Ayarları aç';

  @override
  String get locationErrorDenied =>
      'Konum izni verilmedi. Tekrar deneyebilir ya da ilçeni kendin seçebilirsin.';

  @override
  String get locationErrorDeniedForever =>
      'Konum izni kapalı. Ayarlardan Mecraa için konum iznini açabilir ya da ilçeni kendin seçebilirsin.';

  @override
  String get locationErrorServiceOff =>
      'Cihazının konum servisi kapalı. Ayarlardan açabilir ya da ilçeni kendin seçebilirsin.';

  @override
  String get locationErrorUnavailable =>
      'Konumun alınamadı. Tekrar dene ya da ilçeni kendin seç.';

  @override
  String get locationErrorUnsupported =>
      'Bulunduğun konum Mecraa\'nın hizmet verdiği bir ilçede değil. İlçeni kendin seçebilirsin.';

  @override
  String get locationErrorNetwork =>
      'Sunucuya ulaşılamadı. Bağlantını kontrol edip tekrar dene.';

  @override
  String get locationErrorUnknown => 'Bir şeyler ters gitti. Tekrar dene.';

  @override
  String get locationAttribution =>
      'İlçe sınırları © OpenStreetMap katkıcıları';

  @override
  String locationDistrictLabel(String district, String province) {
    return '$district, $province';
  }

  @override
  String locationCurrentDistrict(String label) {
    return 'İlçe: $label';
  }

  @override
  String get pickerProvinceTitle => 'İl seç';

  @override
  String pickerDistrictTitle(String province) {
    return '$province: ilçe seç';
  }

  @override
  String get pickerLoadError => 'Liste yüklenemedi.';

  @override
  String get profileSetupTitle => 'Profilini oluştur';

  @override
  String get profileSetupBody =>
      'Kullanıcı adını, adını, e-posta adresini ve şifreni belirle. Hepsini sonradan değiştirebilirsin.';

  @override
  String get profileEmailLabel => 'E-posta';

  @override
  String get profileEmailInvalid => 'Geçerli bir e-posta adresi gir.';

  @override
  String get profileEmailTaken => 'Bu e-posta adresi kullanılıyor.';

  @override
  String get profileSetupSubmit => 'Devam et';

  @override
  String get profileUsernameLabel => 'Kullanıcı adı';

  @override
  String get profileUsernameHelper =>
      '3–30 karakter: küçük harf, rakam, nokta ve alt çizgi.';

  @override
  String get profileUsernameAvailable => 'Bu kullanıcı adı uygun.';

  @override
  String get profileUsernameInvalid =>
      '3–30 karakter olmalı; yalnızca küçük harf (Türkçe karakter olmadan), rakam, nokta ve alt çizgi içerebilir. Nokta ile başlayamaz ya da bitemez.';

  @override
  String get profileUsernameTaken => 'Bu kullanıcı adı alınmış.';

  @override
  String get profileUsernameReserved => 'Bu kullanıcı adı kullanılamıyor.';

  @override
  String get profileDisplayNameLabel => 'Ad';

  @override
  String get profileDisplayNameRequired => 'Adını yaz.';

  @override
  String get profileBioLabel => 'Biyografi (isteğe bağlı)';

  @override
  String get profileEdit => 'Profili düzenle';

  @override
  String get profileEditTitle => 'Profili düzenle';

  @override
  String get profileSave => 'Kaydet';

  @override
  String get profileSaved => 'Profil güncellendi.';

  @override
  String get profileDiscardTitle => 'Değişiklikler kaydedilmedi';

  @override
  String get profileDiscardBody => 'Çıkarsan yaptığın değişiklikler kaybolur.';

  @override
  String get profileDiscardKeep => 'Düzenlemeye devam et';

  @override
  String get profileDiscardConfirm => 'Vazgeç';

  @override
  String get profileErrorInvalid => 'Bilgileri kontrol edip tekrar dene.';

  @override
  String get profileErrorNetwork =>
      'Sunucuya ulaşılamadı. Bağlantını kontrol edip tekrar dene.';

  @override
  String get profileErrorUnknown => 'Bir şeyler ters gitti. Tekrar dene.';

  @override
  String get profileLoadError =>
      'Profil güncellenemedi; son bilinen bilgiler gösteriliyor.';

  @override
  String get profileMenu => 'Menü';

  @override
  String get profileMenuDeveloper => 'Geliştirici ekranı';

  @override
  String get profileStatScore => 'Etkileşim Puanı';

  @override
  String get profileStatPosts => 'Gönderi';

  @override
  String get profileStatNetwork => 'Network';

  @override
  String get profileTabPosts => 'Gönderiler';

  @override
  String get profileTabVideos => 'Videolar';

  @override
  String get profileTabTagged => 'Etiketlenenler';

  @override
  String get profilePostsEmptyTitle => 'Henüz gönderi yok';

  @override
  String get profilePostsEmptyBody =>
      'Paylaştığın fotoğraf ve yazılar burada görünecek.';

  @override
  String get profileVideosEmptyTitle => 'Henüz video yok';

  @override
  String get profileVideosEmptyBody => 'Paylaştığın videolar burada görünecek.';

  @override
  String get profileTaggedEmptyTitle => 'Etiketlenen gönderiler';

  @override
  String get profileTaggedEmptyBody =>
      'Diğer kullanıcılar seni fotoğraf veya videolara etiketlediğinde burada görünecek.';

  @override
  String get userProfileNotFoundTitle => 'Kullanıcı bulunamadı';

  @override
  String get userProfileNotFoundBody =>
      'Bu kullanıcı adıyla bir hesap yok ya da hesap artık kullanılamıyor.';

  @override
  String get userProfileLoadError => 'Profil yüklenemedi.';

  @override
  String get userProfileRefreshError =>
      'Profil güncellenemedi; son bilinen bilgiler gösteriliyor.';

  @override
  String userProfilePostsEmptyBody(String username) {
    return '$username henüz gönderi paylaşmadı.';
  }

  @override
  String userProfileVideosEmptyBody(String username) {
    return '$username henüz video paylaşmadı.';
  }

  @override
  String userProfileTaggedEmptyBody(String username) {
    return '$username kullanıcısının etiketlendiği paylaşımlar burada listelenir.';
  }

  @override
  String get devOpenProfile => 'Profil aç';

  @override
  String get devOpenProfileField => 'Kullanıcı adı';

  @override
  String get devOpenProfileSubmit => 'Aç';

  @override
  String get devOpenProfileCancel => 'Vazgeç';

  @override
  String get timeAgoNow => 'ŞİMDİ';

  @override
  String timeAgoMinutes(int minutes) {
    return '$minutes DK';
  }

  @override
  String timeAgoHours(int hours) {
    return '$hours SA';
  }

  @override
  String timeAgoDays(int days) {
    return '$days G';
  }

  @override
  String get createPostOpen => 'Yeni gönderi';

  @override
  String get createPostTitle => 'Yeni Gönderi';

  @override
  String get createPostClose => 'Kapat';

  @override
  String get createPostShare => 'Paylaş';

  @override
  String get createPostSubmit => 'Gönderiyi Paylaş';

  @override
  String get createPostSubmitting => 'Paylaşılıyor…';

  @override
  String get createPostTabPhoto => 'Fotoğraf';

  @override
  String get createPostTabVideo => 'Video';

  @override
  String get createPostTabText => 'Metin';

  @override
  String get createPostPickPhoto => 'Fotoğraf seç';

  @override
  String get createPostPickPhotoHint =>
      'Galeriden seç ya da yeni bir fotoğraf çek.';

  @override
  String get profileAvatarAdd => 'Fotoğraf ekle';

  @override
  String get profileAvatarChange => 'Fotoğrafı değiştir';

  @override
  String get profileAvatarRemove => 'Fotoğrafı kaldır';

  @override
  String get profileAvatarSaving => 'Profil fotoğrafı kaydediliyor';

  @override
  String get createPostChangePhoto => 'Fotoğrafı değiştir';

  @override
  String get createPostRemovePhoto => 'Fotoğrafı kaldır';

  @override
  String get createPostPhotoPreview => 'Seçilen fotoğraf';

  @override
  String get createPostFromGallery => 'Galeriden seç';

  @override
  String get createPostFromCamera => 'Fotoğraf çek';

  @override
  String get createPostCaptionLabel => 'Açıklama';

  @override
  String get createPostCaptionHint => 'Bir açıklama yaz…';

  @override
  String get createPostTextLabel => 'Metin gönderisi';

  @override
  String get createPostTextHint => 'Bugün kentte ne var?';

  @override
  String createPostCounter(int count, int max) {
    return '$count/$max';
  }

  @override
  String get createPostPlaceAdd => 'Mekan veya işletme ekle';

  @override
  String get createPostPlaceAddHint => 'Gönderinde nerede olduğunu göster';

  @override
  String get createPostPlaceRemove => 'Mekanı kaldır';

  @override
  String get createPostVisibilityTitle => 'Kimler görebilir?';

  @override
  String get createPostVisibilityPublic => 'Herkese görünür';

  @override
  String get createPostVisibilityNetwork => 'Networklerim görebilir';

  @override
  String createPostVisibilityPublicHint(String district) {
    return 'Bu gönderi $district Kent Duvarı\'nda herkesle paylaşılır.';
  }

  @override
  String get createPostVisibilityNetworkHint =>
      'Bu gönderiyi yalnızca Network bağlantıların görür.';

  @override
  String get createPostAllowComments => 'Yorumlara izin ver';

  @override
  String get createPostSuccess => 'Gönderin paylaşıldı.';

  @override
  String get createPostDiscardTitle => 'Gönderi silinsin mi?';

  @override
  String get createPostDiscardBody => 'Çıkarsan hazırladığın gönderi kaybolur.';

  @override
  String get createPostDiscardKeep => 'Düzenlemeye devam et';

  @override
  String get createPostDiscardConfirm => 'Sil';

  @override
  String get placeSheetTitle => 'Mekan veya işletme bildir';

  @override
  String placeSheetSubtitle(String district) {
    return '$district içindeki mekanlar';
  }

  @override
  String get placeSheetSearchLabel => 'Mekan adı';

  @override
  String placeSheetAddNew(String name) {
    return '“$name” mekanını ekle';
  }

  @override
  String get placeSheetEmpty =>
      'Bu ilçede henüz mekan eklenmemiş. Adını yazarak ilk mekanı sen ekle.';

  @override
  String get placeSheetNoMatch => 'Eşleşen mekan yok.';

  @override
  String get placeSheetTooShort =>
      'Yeni mekan eklemek için en az 2 karakter yaz.';

  @override
  String get placeSheetLoadError => 'Mekanlar yüklenemedi.';

  @override
  String get photoPickDenied =>
      'Fotoğraflara erişim izni yok. İzni cihaz ayarlarından verebilirsin.';

  @override
  String get photoPickTooLarge => 'Fotoğraf çok büyük. En çok 10 MB olabilir.';

  @override
  String get photoPickUnknown => 'Fotoğraf alınamadı. Tekrar dene.';

  @override
  String get postErrorPhotoTooLarge =>
      'Fotoğraf çok büyük. En çok 10 MB olabilir.';

  @override
  String get postErrorPhotoUnsupported =>
      'Bu dosya desteklenmiyor. JPEG, PNG ya da WebP bir fotoğraf seç.';

  @override
  String get postErrorPhotoRejected =>
      'Fotoğraf yeniden yüklenmeli. Tekrar dene.';

  @override
  String get postErrorPlaceUnavailable =>
      'Seçtiğin mekan artık kullanılamıyor. Başka bir mekan seç.';

  @override
  String get postErrorDistrictRequired =>
      'İlçen belirlenemedi. Konumunu güncelleyip tekrar dene.';

  @override
  String get postErrorNotFound => 'Gönderi bulunamadı.';

  @override
  String get postErrorInvalid =>
      'Gönderi bilgileri kabul edilmedi. Kontrol edip tekrar dene.';

  @override
  String get postErrorNetwork =>
      'Sunucuya ulaşılamadı. Bağlantını kontrol edip tekrar dene.';

  @override
  String get postErrorUnknown => 'Bir şeyler ters gitti. Tekrar dene.';

  @override
  String get postScreenTitle => 'Gönderi';

  @override
  String get postNotFoundTitle => 'Gönderi bulunamadı';

  @override
  String get postNotFoundBody =>
      'Gönderi kaldırılmış olabilir ya da görme iznin yok.';

  @override
  String get postLoadError => 'Gönderi yüklenemedi.';

  @override
  String postPhotoDescription(String username) {
    return '$username kullanıcısının fotoğrafı';
  }

  @override
  String get postVisibilityNetworkBadge => 'Yalnızca networklerin görebilir';

  @override
  String get postGridPhoto => 'Fotoğraf gönderisi';

  @override
  String postGridText(String text) {
    return 'Metin gönderisi: $text';
  }

  @override
  String get postGridLoadError => 'Gönderiler yüklenemedi.';

  @override
  String get postGridLoadMore => 'Daha fazla göster';

  @override
  String get feedTabCity => 'Kent Duvarı';

  @override
  String get feedTabNetwork => 'Network';

  @override
  String get feedCityEmptyTitle => 'Kent Duvarı henüz boş';

  @override
  String feedCityEmptyBody(String district) {
    return '$district için ilk gönderiyi sen paylaş.';
  }

  @override
  String get feedNetworkEmptyTitle => 'Network akışın boş';

  @override
  String get feedNetworkEmptyBody =>
      'Bağlantı kurduğun kişilerin gönderileri burada görünür.';

  @override
  String get feedLoadError => 'Akış yüklenemedi.';

  @override
  String get feedLoadMoreError => 'Devamı yüklenemedi.';

  @override
  String get feedNotifications => 'Bildirimler';

  @override
  String get notificationsEmpty => 'Yeni bildirim yok';

  @override
  String get notificationsLoadError => 'Bildirimler yüklenemedi.';

  @override
  String get notificationConnectionRequest => 'sana bağlantı isteği gönderdi.';

  @override
  String get notificationDecline => 'İsteği reddet';

  @override
  String get notificationConnectionAccepted =>
      'bağlantı isteğini kabul etti. Artık sınırsız mesajlaşabilirsiniz.';

  @override
  String get notificationLike => 'gönderini beğendi.';

  @override
  String get notificationComment => 'gönderine yorum yaptı.';

  @override
  String notificationCommentPreview(String text) {
    return 'yorum yaptı: \"$text\"';
  }

  @override
  String get notificationShare => 'gönderini paylaştı.';

  @override
  String get notificationSettings => 'Bildirim ayarları';

  @override
  String get notificationSettingsHint =>
      'Kapattığın türler telefonuna bildirim olarak gelmez; bildirim listesinde görünmeye devam eder.';

  @override
  String get notificationTopicLikes => 'Beğeniler';

  @override
  String get notificationTopicComments => 'Yorumlar';

  @override
  String get notificationTopicShares => 'Paylaşımlar';

  @override
  String get notificationTopicConnections => 'Bağlantı istekleri';

  @override
  String get notificationTopicMessages => 'Mesajlar';

  @override
  String get notificationSettingsLoadError => 'Ayarlar yüklenemedi.';

  @override
  String get notificationSettingsError => 'Ayar kaydedilemedi. Tekrar dene.';

  @override
  String notificationOthers(int count) {
    return 've $count kişi daha';
  }

  @override
  String get sheetClose => 'Kapat';

  @override
  String serviceSoon(String service) {
    return '$service yakında.';
  }

  @override
  String get commentsTitle => 'Yorumlar';

  @override
  String get commentsEmptyTitle => 'Henüz yorum yok';

  @override
  String get commentsEmptyBody => 'İlk yorumu sen yaz.';

  @override
  String get commentsHint => 'Yorum yaz…';

  @override
  String get commentsSend => 'Paylaş';

  @override
  String get commentsDisabled => 'Bu gönderide yorumlar kapalı.';

  @override
  String get commentsLoadError => 'Yorumlar yüklenemedi.';

  @override
  String get commentsLoadMore => 'Daha fazla yorum';

  @override
  String get commentDelete => 'Yorumu sil';

  @override
  String get shareTitle => 'Network’e Gönder';

  @override
  String get shareSubtitle => 'Bağlantı seçerek gönderiyi ilet';

  @override
  String get shareSend => 'Gönder';

  @override
  String get shareSent => 'Gönderildi';

  @override
  String get shareEmptyTitle => 'Henüz bağlantın yok';

  @override
  String get shareEmptyBody =>
      'Bağlantı kurduğun kişilere gönderi iletebilirsin.';

  @override
  String get shareLoadError => 'Bağlantıların yüklenemedi.';

  @override
  String get likeError => 'Beğeni kaydedilemedi. Tekrar dene.';

  @override
  String get connectionError => 'İşlem tamamlanamadı. Tekrar dene.';

  @override
  String get connectionDisconnectTitle => 'Bağlantı kaldırılsın mı?';

  @override
  String connectionDisconnectBody(String username) {
    return '$username ile Network bağlantın sona erer.';
  }

  @override
  String get connectionDisconnectConfirm => 'Kaldır';

  @override
  String get connectionCancel => 'Vazgeç';

  @override
  String get connectionListTitle => 'Network';

  @override
  String get connectionListEmptyTitle => 'Henüz bağlantı yok';

  @override
  String get connectionListEmptyOwn =>
      'Network isteklerin kabul edildikçe bağlantıların burada görünür.';

  @override
  String get connectionListEmptyOther =>
      'Bu kişinin görebileceğin bir bağlantısı yok.';

  @override
  String get connectionListError => 'Bağlantılar yüklenemedi.';

  @override
  String get connectionListRetry => 'Tekrar dene';

  @override
  String get connectionListRemove => 'Çıkar';

  @override
  String connectionListRemoved(String username) {
    return '$username Network\'ünden çıkarıldı.';
  }

  @override
  String get profileMoreOptions => 'Diğer seçenekler';

  @override
  String get blockUser => 'Engelle';

  @override
  String get unblockUser => 'Engeli kaldır';

  @override
  String blockConfirmTitle(String username) {
    return '$username engellensin mi?';
  }

  @override
  String get blockConfirmBody =>
      'Birbirinizin profilini, gönderilerini ve yorumlarını göremezsiniz. Network bağlantınız varsa sona erer. Karşı tarafa bildirim gitmez.';

  @override
  String blockDone(String username) {
    return '$username engellendi.';
  }

  @override
  String get unblockDone => 'Engel kaldırıldı.';

  @override
  String get blockedTitle => 'Bu kullanıcıyı engelledin';

  @override
  String get blockedBody =>
      'Engeli kaldırana kadar birbirinizin gönderilerini ve yorumlarını göremezsiniz.';

  @override
  String get wallFormatPhoto => 'Fotoğraf';

  @override
  String wallFormatVideo(String duration) {
    return 'Video • $duration';
  }

  @override
  String get wallFormatText => 'Metin';

  @override
  String wallCounter(int index, int total) {
    return '$index/$total';
  }

  @override
  String get wallPrevious => 'Önceki gönderi';

  @override
  String get wallNext => 'Sonraki gönderi';

  @override
  String postVideoDescription(String username) {
    return '$username kullanıcısının videosu';
  }

  @override
  String get postVideoError => 'Video oynatılamadı.';

  @override
  String get createPostPickVideo => 'Video seç';

  @override
  String get createPostPickVideoHint => 'En fazla 60 saniye ve 100 MB.';

  @override
  String get createPostChangeVideo => 'Videoyu değiştir';

  @override
  String get createPostRemoveVideo => 'Videoyu kaldır';

  @override
  String get createPostRecordVideo => 'Video çek';

  @override
  String get createPostVideoSelected => 'Seçilen video';

  @override
  String createPostVideoUploading(int percent) {
    return 'Video yükleniyor… %$percent';
  }

  @override
  String get createPostVideoProcessing => 'Video işleniyor…';

  @override
  String get videoPickTooLarge => 'Video çok büyük. En çok 100 MB olabilir.';

  @override
  String get postErrorVideoTooLarge => 'Video 100 MB\'den büyük olamaz.';

  @override
  String get postErrorVideoTooLong => 'Video 60 saniyeden uzun olamaz.';

  @override
  String get postErrorVideoUnsupported => 'Bu dosya video olarak okunamadı.';

  @override
  String get postErrorVideoFailed => 'Video işlenemedi. Başka bir video dene.';

  @override
  String get postErrorCommentsDisabled => 'Bu gönderide yorumlar kapalı.';

  @override
  String get postErrorShareNotAllowed => 'Bu gönderi iletilemiyor.';

  @override
  String get messagesTitle => 'Mesajlar';

  @override
  String get messagesSearchHint => 'Sohbetlerde ara';

  @override
  String get messagesEmptyTitle => 'Henüz mesajın yok';

  @override
  String get messagesEmptyBody =>
      'Bir profildeki Mesaj Gönder düğmesiyle sohbet başlatabilirsin.';

  @override
  String get messagesNoMatchTitle => 'Eşleşen sohbet bulunamadı';

  @override
  String get messagesNoMatchBody => 'Farklı bir kullanıcı adı deneyebilirsin.';

  @override
  String get messagesLoadError => 'Mesajlar yüklenemedi.';

  @override
  String messagesPreviewMine(String text) {
    return 'Sen: $text';
  }

  @override
  String get messagesPreviewPost => 'Bir gönderi paylaştı';

  @override
  String messagesUnread(int count) {
    return '$count okunmamış mesaj';
  }

  @override
  String get chatToday => 'BUGÜN';

  @override
  String get chatYesterday => 'Dün';

  @override
  String get chatInputHint => 'Mesaj yaz…';

  @override
  String get chatSend => 'Gönder';

  @override
  String get chatEmptyTitle => 'Sohbeti başlat';

  @override
  String chatEmptyBody(String username) {
    return '$username ile henüz mesajlaşmadınız.';
  }

  @override
  String get chatLoadError => 'Sohbet yüklenemedi.';

  @override
  String get chatOptions => 'Sohbet seçenekleri';

  @override
  String get chatViewProfile => 'Profili gör';

  @override
  String get chatDelete => 'Sohbeti sil';

  @override
  String get chatDeleteTitle => 'Sohbet silinsin mi?';

  @override
  String chatDeleteBody(String username) {
    return 'Sohbet yalnızca senin tarafında silinir. $username mesajları görmeye devam eder.';
  }

  @override
  String get chatDeleted => 'Sohbet silindi.';

  @override
  String get chatSharedPost => 'Paylaşılan gönderi';

  @override
  String get chatSharedPostGone => 'Bu gönderi artık görüntülenemiyor.';

  @override
  String chatAwaitingAcceptance(String username) {
    return '$username mesajını kabul edince yazmaya devam edebilirsin.';
  }

  @override
  String get chatCannotSend => 'Bu sohbete şu anda mesaj gönderemezsin.';

  @override
  String get chatErrorNotAllowed => 'Bu kişiye mesaj gönderemezsin.';

  @override
  String get chatErrorRequestPending =>
      'İlk mesajın kabul edilmeden yenisini gönderemezsin.';

  @override
  String get chatErrorNotFound => 'Bu sohbet artık yok.';

  @override
  String get chatErrorNetwork =>
      'Bağlantı kurulamadı. İnternetini kontrol edip tekrar dene.';

  @override
  String get chatErrorUnknown => 'Mesaj gönderilemedi. Tekrar dene.';

  @override
  String get profileMessage => 'Mesaj Gönder';

  @override
  String get messagesPreviewPhoto => 'Fotoğraf';

  @override
  String get messagesPreviewVideo => 'Video';

  @override
  String get messagesRequests => 'Mesaj istekleri';

  @override
  String messagesRequestsCount(int count) {
    return '$count istek';
  }

  @override
  String get requestsEmptyTitle => 'Bekleyen istek yok';

  @override
  String get requestsEmptyBody =>
      'Bağlantın olmayan kişilerin mesajları önce buraya düşer.';

  @override
  String get requestsHint =>
      'Bir isteği kabul edersen sohbet mesajlarına taşınır. Bağlantı kurulmaz.';

  @override
  String chatRequestNotice(String username) {
    return '$username sana mesaj göndermek istiyor. Kabul edene kadar yalnızca bir mesaj gönderebilir.';
  }

  @override
  String get chatAccept => 'Kabul et';

  @override
  String get chatRequestDelete => 'Sil';

  @override
  String get chatAccepted => 'İstek kabul edildi.';

  @override
  String get chatAttach => 'Fotoğraf ya da video gönder';

  @override
  String get chatAttachTitle => 'Medya gönder';

  @override
  String get chatAttachPhoto => 'Fotoğraf seç';

  @override
  String get chatAttachVideo => 'Video seç';

  @override
  String get chatAttachCamera => 'Fotoğraf çek';

  @override
  String get chatViewOnce => 'Tek gösterimlik gönder';

  @override
  String get chatViewOnceHint =>
      'Karşı taraf yalnızca bir kez açabilir; sonra silinir.';

  @override
  String get chatViewOncePhoto => 'Tek gösterimlik fotoğraf';

  @override
  String get chatViewOnceVideo => 'Tek gösterimlik video';

  @override
  String get chatViewOnceOpen => 'Görmek için dokun';

  @override
  String get chatViewOnceOpened => 'Açıldı';

  @override
  String get chatViewOnceSent => 'Gönderildi';

  @override
  String get chatMediaSending => 'Gönderiliyor…';

  @override
  String get chatMediaError => 'Medya gönderilemedi. Tekrar dene.';

  @override
  String get chatMediaOpenError => 'Medya açılamadı.';

  @override
  String get chatMediaClose => 'Kapat';

  @override
  String get chatErrorAlreadyOpened => 'Bu mesaj daha önce açıldı.';

  @override
  String get presenceOnline => 'Çevrimiçi';

  @override
  String get presenceActiveTitle => 'Aktif Networkler';

  @override
  String get presenceSettings => 'Mesaj ayarları';

  @override
  String get presenceShow => 'Çevrimiçi durumumu göster';

  @override
  String get presenceShowHint =>
      'Kapatırsan bağlantıların seni çevrimiçi görmez, sen de onların durumunu göremezsin.';

  @override
  String get presenceError => 'Ayar kaydedilemedi. Tekrar dene.';

  @override
  String get storyRailLabel => 'Hikayeler';

  @override
  String get storyAdd => 'Ekle';

  @override
  String get storyMine => 'Hikayen';

  @override
  String storyOf(String username) {
    return '$username hikayesi';
  }

  @override
  String get storyCreateTitle => 'Yeni hikaye';

  @override
  String get storyCreatePickTitle => 'Fotoğraf ya da video seç';

  @override
  String get storyCreatePickHint => 'Hikayen 24 saat boyunca görünür.';

  @override
  String get storyCreatePhoto => 'Fotoğraf';

  @override
  String get storyCreateVideo => 'Video';

  @override
  String get storyCreateRemoveMedia => 'Seçimi kaldır';

  @override
  String get storyCreatePlaceHint => 'Hikayende nerede olduğunu göster';

  @override
  String storyVisibilityPublicHint(String district) {
    return 'Bu hikaye $district ilçesindeki herkese 24 saat görünür.';
  }

  @override
  String get storyVisibilityNetworkHint =>
      'Bu hikayeyi yalnızca Network bağlantıların 24 saat görür.';

  @override
  String get storyCreateSubmit => 'Hikayeyi Paylaş';

  @override
  String get storyCreateSuccess => 'Hikayen paylaşıldı.';

  @override
  String get storyDiscardTitle => 'Hikaye silinsin mi?';

  @override
  String get storyDiscardBody => 'Çıkarsan hazırladığın hikaye kaybolur.';

  @override
  String get storyClose => 'Kapat';

  @override
  String get storySoundOn => 'Sesi aç';

  @override
  String get storySoundOff => 'Sesi kapat';

  @override
  String get storyPrevious => 'Önceki hikaye';

  @override
  String get storyNext => 'Sonraki hikaye';

  @override
  String storyPosition(int current, int total) {
    return 'Hikaye $current / $total';
  }

  @override
  String get storyDelete => 'Hikayeyi sil';

  @override
  String get storyDeleteTitle => 'Hikaye silinsin mi?';

  @override
  String get storyDeleteBody => 'Bu hikaye herkes için kaldırılır.';

  @override
  String get storyDeleteConfirm => 'Sil';

  @override
  String get storyDeleteCancel => 'Vazgeç';

  @override
  String get storyDeleteError => 'Hikaye silinemedi. Tekrar dene.';

  @override
  String get storyVideoError => 'Video oynatılamadı.';

  @override
  String get storyReplyHint => 'Hikayeye yanıt ver';

  @override
  String get storyReplySend => 'Gönder';

  @override
  String get storyHeart => 'Kalp gönder';

  @override
  String get storyReplySent => 'Yanıtın gönderildi.';

  @override
  String get storyHeartSent => 'Kalp gönderildi.';

  @override
  String get storyGone => 'Bu hikaye artık yok.';

  @override
  String get storyViewers => 'Görenler';

  @override
  String storyViewCount(int count) {
    return '$count görüntüleme';
  }

  @override
  String get storyViewersEmpty => 'Henüz kimse görmedi.';

  @override
  String get storyViewersError => 'Görenler yüklenemedi.';

  @override
  String get storyViewersMore => 'Daha fazla göster';

  @override
  String get storyArchiveAdd => 'Arşive ekle';

  @override
  String get storyArchiveRemove => 'Arşivden çıkar';

  @override
  String get storyArchiveAdded => 'Hikaye arşive eklendi.';

  @override
  String get storyArchiveAddedFull =>
      'Hikaye arşive eklendi. Arşiv dolu olduğu için en eski hikaye çıkarıldı.';

  @override
  String get storyArchiveRemoved => 'Hikaye arşivden çıkarıldı.';

  @override
  String get storyArchiveError => 'Arşiv güncellenemedi. Tekrar dene.';

  @override
  String get storyArchiveRemoveTitle => 'Arşivden çıkarılsın mı?';

  @override
  String get storyArchiveRemoveBody =>
      'Bu hikayenin 24 saati doldu. Arşivden çıkarırsan kalıcı olarak silinir.';

  @override
  String get storyArchiveRemoveConfirm => 'Çıkar';

  @override
  String get profileStoriesTabs => 'Hikaye sekmeleri';

  @override
  String get profileStoriesRecent => 'Son Hikayeler';

  @override
  String get profileStoriesArchive => 'Hikaye Arşivi';

  @override
  String get profileStoriesNew => 'Yeni';

  @override
  String get profileStoriesNewLabel => 'Yeni hikaye ekle';

  @override
  String profileStoriesCount(int count, int limit) {
    return '$count/$limit';
  }

  @override
  String get profileStoriesRecentEmpty => 'Son 24 saatte hikaye paylaşmadın.';

  @override
  String get profileStoriesArchiveEmpty =>
      'Arşivin boş. Bir hikayeni açıp arşive ekleyebilirsin.';

  @override
  String get profileStoriesArchiveHint => 'Arşivini yalnızca sen görürsün.';

  @override
  String get profileStoriesArchiveError => 'Arşiv yüklenemedi.';

  @override
  String profileStoryItem(int index) {
    return 'Hikaye $index';
  }

  @override
  String profileStoryArchived(int index) {
    return 'Arşivdeki hikaye $index';
  }

  @override
  String get chatStoryReplyMine => 'Hikayesine yanıt verdin';

  @override
  String get chatStoryReplyTheirs => 'Hikayene yanıt verdi';

  @override
  String get chatStoryOpen => 'Hikayeyi aç';

  @override
  String messagesPreviewStory(String text) {
    return 'Hikayeye yanıt: $text';
  }

  @override
  String get searchOpen => 'Ara';

  @override
  String get searchHint => 'Kişi, mekan veya gönderi ara';

  @override
  String get searchClear => 'Aramayı temizle';

  @override
  String get searchKinds => 'Sonuç türü';

  @override
  String get searchKindAll => 'Tümü';

  @override
  String get searchKindPeople => 'Kişiler';

  @override
  String get searchKindPlaces => 'Mekanlar';

  @override
  String get searchKindPosts => 'Gönderiler';

  @override
  String searchGuideTitle(String district) {
    return '$district içinde ara';
  }

  @override
  String get searchGuideBody =>
      'Bir isim, kullanıcı adı, mekan ya da gönderide geçen bir kelime yaz. Sonuçlar yalnızca bulunduğun ilçeden gelir.';

  @override
  String get searchEmptyTitle => 'Sonuç bulunamadı';

  @override
  String get searchEmptyBody =>
      'Farklı bir kişi, mekan veya anahtar kelime deneyebilirsin.';

  @override
  String get searchError =>
      'Arama yapılamadı. Bağlantını kontrol edip tekrar dene.';

  @override
  String get searchUnavailable =>
      'Arama şu an kullanılamıyor. Biraz sonra tekrar dene.';

  @override
  String get searchDistrictRequired =>
      'Arama yapmak için önce ilçeni seçmelisin.';

  @override
  String searchResultCount(int count) {
    return '$count sonuç';
  }

  @override
  String get searchSeeAll => 'Tümünü gör';

  @override
  String get searchLoadMore => 'Daha fazla göster';

  @override
  String get searchLoadMoreError => 'Devamı yüklenemedi.';

  @override
  String searchPlaceMeta(String district, int count) {
    return '$district · $count gönderi';
  }

  @override
  String get placeTitle => 'Mekan';

  @override
  String placePostCount(int count) {
    return '$count gönderi';
  }

  @override
  String placeLocation(String district, String province) {
    return '$district, $province';
  }

  @override
  String get placeEmptyTitle => 'Henüz gönderi yok';

  @override
  String get placeEmptyBody =>
      'Bu mekanda paylaşılan gönderiler burada görünür.';

  @override
  String get placeMissingTitle => 'Mekan bulunamadı';

  @override
  String get placeMissingBody =>
      'Bu mekan kaldırılmış ya da başka bir ilçede olabilir.';

  @override
  String get placeLoadError => 'Mekan yüklenemedi.';
}
