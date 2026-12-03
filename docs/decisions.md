# Kararlar

Ürün ve mimari kararlarının kaydı. Yeni karar en alta, tarihiyle eklenir. Bir karar değişirse eski satır silinmez; "Değişti" olarak işaretlenir ve yeni karar ayrı satır olarak yazılır.

## Kesin ürün kararları

`CLAUDE.md` içindeki değişmez kurallar. Kod bunları her zaman korur; her biri için backend testi yazılır.

| Tarih | Konu | Karar |
| --- | --- | --- |
| 2026-12-03 | Sepet | Sepet tek restorana aittir. Farklı restorandan ürün eklenirse kullanıcıya sepeti boşaltma onayı sorulur. |
| 2026-12-03 | Ödeme | Ödeme kapıda yapılır: `cash_on_delivery` ya da `card_on_delivery`. `payment_method` alanı `online` değerini de içerir ama ilk sürümde arayüzde gösterilmez ve API bu değeri reddeder. |
| 2026-12-03 | Teslimat | Teslimatı restoran kendi kuryesiyle yapar. Sipariş durumu restoran panelinden elle ilerler: Yeni, Hazırlanıyor, Yola çıktı, Teslim edildi. Restoran siparişi reddedebilir. |
| 2026-12-03 | Kent Duvarı | Kent Duvarı ilçe bazlıdır. GPS konumu ilçeye çevrilir; gönderi ve restoran ilçe kimliğiyle saklanır. Ham GPS koordinatı saklanmaz. |
| 2026-12-03 | Network | Network bağlantısı çift taraflıdır (istek ve kabul). Kabul edilmeden sınırsız mesajlaşma açılmaz. |
| 2026-12-03 | Etkileşim puanı | Puan beğeni, yorum ve paylaşımdan hesaplanır. Her etkileşim `engagement_events` tablosuna olay olarak yazılır; puan bu olaylardan türetilir ve yeniden hesaplanabilir. Geri alınan etkileşim puanı da geri alır. |
| 2026-12-03 | Sipariş kalemleri | Sipariş kalemleri fiyatı sipariş anındaki haliyle kopyalar. Menü ürünü silinmez, pasife alınır. |
| 2026-12-03 | Restoran onayı | Restoran, yönetim onayı olmadan sipariş alamaz. |
| 2026-12-03 | Kayıt | Kayıt telefon numarası ve SMS doğrulamasıyla yapılır. |

## Varsayımlar

Değişebilir; değişirse bu tabloya yeni satır eklenir.

| Tarih | Konu | Varsayım |
| --- | --- | --- |
| 2026-12-03 | Puan ağırlıkları | Beğeni 1, yorum 3, paylaşım 5; aynı kişiden aynı gönderiye tekrar sayılmaz. Ağırlıklar kodda sabit değil, yapılandırmadan okunur. |
| 2026-12-03 | Komisyon | `orders.commission_rate` alanı vardır, varsayılanı 0'dır. |
| 2026-12-03 | Restoran paneli | Ayrı uygulama değildir; kurumsal hesapta açılan bölümdür. |

## Açık konular

| Konu | Soru |
| --- | --- |
| Komisyon | İlk sürümde alınacak mı, ücretsiz mi başlanacak? |
| Puanın faydası | Puan kullanıcıya ne kazandıracak (öne çıkma, rozet, indirim)? |
| Pilot bölge | Hangi ilçe ya da ilçelerle açılacak? |

## Mimari ve teknik kararlar

| Tarih | Konu | Karar | Neden |
| --- | --- | --- | --- |
| 2026-12-03 | ORM ve migration | TypeORM (`@nestjs/typeorm`). `synchronize` her ortamda kapalıdır; şema yalnızca migration ile değişir. Migration'lar derlenmiş çıktıdan (`dist/`) çalıştırılır. | NestJS'in birinci taraf entegrasyonu; PostGIS `geometry`/`geography` tiplerini yerel destekler (ilçe sınırı eşlemesi için gerekli). |
| 2026-12-03 | API araç zinciri | NestJS 12 varsayılanları: ESM, Vitest, oxlint. Göreli import'lar `.js` ile biter. | `nest new` çıktısı; ayrıca Jest/ESLint kurulmadı. |
| 2026-12-03 | NestJS Observe | İskeletin kendiliğinden eklediği `@nestjs/observe` (dış servise telemetri) ve `@nestjs/mau` (dağıtım aracı) kaldırıldı. | Onaylı bağımlılık listesinde yok; hata izleme Faz 7'de ayrıca kararlaştırılacak. |
| 2026-12-03 | Sağlık ucu | `GET /health`, veritabanına `SELECT 1` atar: 200 `{"status":"ok","database":"up"}` ya da 503. `@nestjs/terminus` kullanılmadı. | Tek kontrol için ek bağımlılık gerekmiyor. Redis ve Meilisearch kontrolleri, istemcileri eklendiğinde gelir. |
| 2026-12-03 | Ortam değişkenleri | Kök dizinde tek `.env`; Docker Compose ve API aynı dosyayı okur. API açılışta `class-validator` ile doğrular. | Tek doğruluk kaynağı; hatalı yapılandırma açılışta yakalanır. |
| 2026-12-03 | Yerel portlar | API 3100, PostgreSQL 5433, Redis 6380, Meilisearch 7701 (yalnızca 127.0.0.1'e bağlanır). | Varsayılan portlar geliştirme makinesinde başka projelerce kullanılıyor. |
| 2026-12-03 | Mobil paket kimliği | `com.mecraa.mecraa` (varsayım; mağaza başvurusundan önce kesinleşmeli). Platformlar: iOS ve Android. | — |
| 2026-12-03 | Mobil API adresi | `--dart-define=API_BASE_URL` ile verilir; varsayılan `http://localhost:3100`. Düz HTTP yalnızca yerel adreslere (iOS `NSAllowsLocalNetworking`) ve Android debug derlemesine açıktır. | Üretim trafiği HTTPS olacak. |
| 2026-12-03 | Riverpod | Kod üretimi (`riverpod_generator`) kullanılmıyor; sağlayıcılar elle yazılır. | Daha az araç; ihtiyaç doğarsa yeniden değerlendirilir. |
| 2026-12-03 | Yazı tipleri | Wix Madefor Display, Instrument Sans ve Source Code Pro değişken yazı tipi dosyaları olarak uygulamaya gömülür (`apps/mobile/assets/fonts`, SIL OFL lisans dosyalarıyla). `google_fonts` paketi kullanılmaz. | Çalışma anında indirme çevrimdışı ilk açılışta ve testlerde sorun çıkarır. |
| 2026-12-03 | Tema eşlemesi | Tasarım renkleri Material 3 `ColorScheme` alanlarına bire bir yazılır (`fromSeed` yok). `ColorScheme`/`TextTheme` karşılığı olmayan belirteçler (dekoratif vurgular, `surface-variant`, ince çizgi rengi, `mono-sm`) `AzureaTokens` tema uzantısındadır. | Tasarım dosyası tek doğruluk kaynağı; türetilmiş renk istenmiyor. |
| 2026-12-03 | Mobil yazı ölçeği | `displayLarge` ve `headlineLarge`, tasarımdaki `-mobile` değerlerini kullanır (28 ve 24 px). Geniş değerler (36 ve 34 px) `AppTypography` içinde ayrıca durur. | Uygulama yalnızca telefon hedefliyor. |
| 2026-12-03 | Tema modu | Uygulama sistemin açık/koyu ayarını izler; uygulama içi tema anahtarı yok. | İhtiyaç doğarsa ayarlar ekranıyla birlikte eklenir. |
| 2026-12-03 | Tema önizlemesi | Belirteçleri gösteren geliştirici ekranı (`/theme-preview`) sağlık ekranından açılır. Gerçek ana ekran gelince ikisi de kullanıcı akışından çıkarılacak. | Faz 0 bitiş ölçütü: tema örnek bir ekranda görünür. |
| 2026-12-03 | Bağlantı düğmesi | Dört durum, Network terimiyle: `Network` (bağlantı yok), `İstek gönderildi`, `Kabul et` (gelen istek), `UnNetwork` (bağlı). Stitch'teki tek taraflı "Takip et" kullanılmaz. | Network bağlantısı çift taraflıdır (istek ve kabul). |
| 2026-12-03 | Ortak bileşenler | `lib/core/widgets` altındaki bileşenler yalnızca sunum katmanıdır: veri parametreyle gelir, her etkileşim geri çağrıyla bildirilir; sağlayıcı ya da ağ çağrısı içermezler. Video kartı şimdilik yalnızca görseldir (kapak, süre, oynat/ses düğmeleri); oynatıcı Faz 2'de eklenir. | Aynı bileşen Kent Duvarı, Network akışı ve profilde kullanılacak; oynatıcı paketi ayrı bir bağımlılık kararıdır. |
| 2026-12-03 | Logolar | Mecraa işareti ve 11 servis logosu henüz depoda yok: Stitch dışa aktarımındaki görsel adresleri Google oturumu istiyor, indirilemedi. Bileşenler yer tutucu kullanır ("M" harf işareti, Material simgeleri) ve logoları `ImageProvider` parametresiyle kabul eder. | Logo dosyaları sağlanınca yalnızca varlık eklenir, bileşen değişmez. |
| 2026-12-03 | Bileşen galerisi | Tüm ortak bileşenleri durumlarıyla gösteren geliştirici ekranı (`/component-gallery`) sağlık ekranından açılır. Gerçek ana ekran gelince kullanıcı akışından çıkarılacak. | Bileşenlerin açık ve koyu temada gözle doğrulanması. |
| 2026-12-03 | CI | GitHub Actions, tek iş akışı (`.github/workflows/ci.yml`): `api` ve `mobile` işleri her gönderimde ve pull request'te, `mobile-ios` yalnızca `main` dalına gönderimde çalışır. Dağıtım, imzalı derleme ve kapsam raporu yok. | macOS koşucuları Linux'a göre çok daha pahalı; Android derlemesi her PR'da yeterli sinyal verir. |
| 2026-12-03 | CI veritabanı | e2e testleri için PostgreSQL, `infra/docker-compose.yml` ve `.env.example` ile başlatılır (GitHub `services` tanımı kullanılmaz). Redis ve Meilisearch, kullanan kod gelene kadar başlatılmaz. | CI ile yerel ortam aynı imajı ve yapılandırmayı kullanır; tek tanım. |
| 2026-12-03 | Araç sürümleri | Node 24 (`apps/api/.nvmrc`), Flutter 3.47.2 (iş akışında `FLUTTER_VERSION`), Android derlemesi için JDK 21. | CI ve yerel ortam aynı sürümle çalışır. |
| 2026-12-03 | Dart biçimi | `dart format --set-exit-if-changed lib test` CI'da zorunludur; biçimlenmemiş kod iş akışını kırar. | Biçim tartışması olmaz, diff'ler temiz kalır. |
| 2026-12-03 | Kayıt ve giriş | Tek akış: telefon numarası girilir, SMS koduyla doğrulanır; numara kayıtlı değilse hesap o anda açılır. Kayıtta yalnızca telefon alınır; ad ve kullanıcı adı profil maddesinde (Faz 1) eklenir. | Kullanıcı "üye miyim" diye düşünmez; tek ekran, tek uç. |
| 2026-12-03 | Telefon numarası | Yalnızca Türkiye cep numaraları kabul edilir; E.164 biçiminde (`+905XXXXXXXXX`) saklanır. | İlk sürüm Türkiye'de ilçe bazlı açılıyor. |
| 2026-12-03 | SMS sağlayıcı | Henüz seçilmedi. Gönderim `SmsSender` soyutlamasının arkasındadır; geliştirmede `LogSmsSender` kodu API günlüğüne yazar, SMS göndermez. `NODE_ENV=production` iken gerçek sağlayıcı yoksa API açılmaz. | Sağlayıcı seçimi ticari bir karar; yayından önce verilmeli. Günlüğe kod yazan sürümün üretime çıkması engellenir. |
| 2026-12-03 | Doğrulama kodu | 6 hane, 180 sn geçerli, en çok 5 deneme, yeniden gönderim için 60 sn bekleme, numara başına saatte en çok 5 kod (değerler ortam değişkeninden). Yeni kod eskisini geçersiz kılar. Kod veritabanında yalnızca HMAC-SHA256 özeti olarak durur. Sınırlar veritabanından sayılır; IP bazlı sınır yok. | Kaba kuvvet ve SMS maliyeti koruması. IP bazlı sınır Redis ile birlikte Faz 7 sertleştirmesinde ele alınır. |
| 2026-12-03 | Oturum | Erişim belirteci JWT (15 dk, `sub` ve cihaz kimliği). Yenileme belirteci rastgele, 30 gün geçerli, `devices` tablosunda yalnızca SHA-256 özeti durur ve her yenilemede değişir. Eski bir yenileme belirteci yeniden kullanılırsa o cihazın oturumu iptal edilir. Koruyucu her istekte cihaz oturumunun iptal edilmediğini de denetler; çıkış erişim belirtecini anında geçersiz kılar. | Çalınan belirtecin ömrü kısalır ve tekrar kullanımı fark edilir; veritabanı sızıntısında belirteçler kullanılamaz. |
| 2026-12-03 | Kimlik hata sözleşmesi | Hata gövdesi `{statusCode, code, message}` (+ `retryAfterSeconds`, `attemptsLeft`). Kodlar: `unauthorized`, `otp_invalid`, `otp_expired`, `otp_attempts_exceeded`, `otp_resend_too_soon`, `otp_rate_limited`, `sms_unavailable`, `session_expired`, `account_suspended`. Kod hataları 400, sınırlar 429, askıdaki hesap 403; 401 yalnızca oturum için. | Mobil, mesajı makine kodundan seçer; 401 tek anlam taşıdığı için otomatik yenileme güvenle çalışır. |
| 2026-12-03 | Kimlik bağımlılıkları | API: `@nestjs/jwt`. Mobil: `flutter_secure_storage` (oturum Keychain/Keystore'da tutulur). Passport eklenmedi. | JWT imzalama için resmi paket; belirteçler düz tercih dosyasında saklanmamalı. Tek strateji için Passport gereksiz. |
| 2026-12-03 | AuthModule | `@Global()`; `AccessTokenGuard` ve `@CurrentAuth()` her modülde doğrudan kullanılır. `users` tablosuna yalnızca `UsersService` üzerinden erişir. | Her modülün AuthModule'ü ayrıca içe aktarması gerekmez. |
| 2026-12-03 | KVKK onayı | Kayıt ekranında açık rıza/aydınlatma onayı yok; Faz 7'ye (yayın hazırlığı) bırakıldı. | Metinler henüz hazır değil. Yayından önce zorunlu. |
| 2026-12-03 | Giriş sonrası ekran | Giriş yapan kullanıcı şimdilik geliştirici sağlık ekranına düşer (çıkış düğmesi oradadır). Kimlik ekranlarının Stitch tasarımı yok; Azurea belirteçleriyle tasarlandı. | Ana ekran Faz 2'de gelir. |
| 2026-12-03 | İlçe verisi | 973 ilçenin sınırı OpenStreetMap kaynaklı geoBoundaries paketinden (TUR ADM2/ADM1, sadeleştirilmiş, 2021) alındı; `apps/api/data/districts-tr.geojson.gz` olarak depoda durur. Lisans ODbL: uygulamada "© OpenStreetMap katkıcıları" atfı gösterilir (konum ekranında). Tüm Türkiye yüklenir. İl merkezi ilçeleri "Merkez" adıyla saklanır. | GADM ticari kullanıma kapalı. Pilot ilçe henüz belli değil ve veri küçük (0,8 MB). |
| 2026-12-03 | İlçe verisinin yüklenmesi | Şema migration ile, satırlar `npm run geo:import` ile yüklenir. Komut tekrar çalıştırılabilir; ilçeler il kodu ve adla eşleşir, kimlikler değişmez. e2e testleri de aynı dosyayı yükleyip bilinen noktaları (Kadıköy, Çankaya, Konak) denetler. | Migration'da megabaytlarca veri taşımamak; bozuk veri dosyası CI'da yakalanır. |
| 2026-12-03 | Konumdan ilçe | `PUT /users/me/district` koordinatı gövdede alır, PostGIS ile ilçeyi bulur ve yalnızca `users.district_id`, `district_source` (`gps`/`manual`) ve `district_updated_at` alanlarını yazar. Koordinat saklanmaz, günlüğe yazılmaz, URL'de taşınmaz. Sınırın en çok 2 km dışındaki nokta en yakın ilçeye bağlanır; daha uzağı `location_unsupported` (422) döner. | Değişmez kural: ham GPS saklanmaz. Kıyı, iskele ve sadeleştirilmiş sınırlar için tolerans gerekir. |
| 2026-12-03 | Elle ilçe seçimi | Konum izni yoksa ya da konum desteklenmiyorsa kullanıcı il ve ilçeyi listeden seçer. Elle seçim GPS ile aynı hakları verir; kaynağı `manual` olarak kaydedilir. | Konum izni vermeyen kullanıcı uygulamayı kullanabilmeli. Kaynak alanı ileride kısıtlama yapmaya imkân verir. |
| 2026-12-03 | İlçenin güncellenmesi | Uygulama açıldığında ve ön plana geldiğinde, izin zaten verilmişse ilçe arka planda yeniden bulunur (en sık 10 dakikada bir); izin istenmez, hata gösterilmez. Arka planda konum alınmaz. Yalnızca "uygulamayı kullanırken" izni ve yaklaşık konum istenir (Android'de yalnızca `ACCESS_COARSE_LOCATION`). | İlçe düzeyi için hassas ya da sürekli konum gerekmez. |
| 2026-12-03 | İlçe zorunluluğu | Giriş yapan kullanıcı, ilçesi belirlenmeden uygulamanın geri kalanına geçemez; yönlendirici konum ekranına gönderir. | Girişten sonraki her şey ilçe bazlıdır. |
| 2026-12-03 | Konum bağımlılığı | Mobil: `geolocator` (konum izni ve konum okuma). API'ye bağımlılık eklenmedi; PostGIS sorguları TypeORM ile yazılır. | Flutter'da konum için yaygın, bakımı süren paket. |
| 2026-12-03 | Profil alanları | Profil: kullanıcı adı, görünen ad (en çok 50 karakter) ve biyografi (en çok 150 karakter). Web sitesi bağlantısı ve onay rozeti yok. Alanlar `users` tablosundadır (`username`, `display_name`, `bio`). | İlk sürüm için yeterli; bağlantı ve rozet ayrı ürün kararları. |
| 2026-12-03 | Kullanıcı adı kuralları | 3–30 karakter; küçük harf (Türkçe karakter yok), rakam, nokta ve alt çizgi; nokta ile başlayamaz, bitemez, art arda iki nokta olamaz. Girdi küçük harfe çevrilip saklanır, böylece benzersizlik büyük/küçük harfe duyarsızdır. Ayrılmış adlar (`admin`, `mecraa`, `destek` vb.) alınamaz. Kullanıcı adı serbestçe değiştirilebilir; sıklık sınırı yok. Kural hem DTO'da hem veritabanı kısıtında denetlenir. | Adlar bağlantılarda ve aramada kullanılacak; taklit ve karışıklık önlenir. Değişim sınırı ihtiyaç doğarsa eklenir. |
| 2026-12-03 | Profil uçları | `PATCH /users/me` (kısmi güncelleme; boş biyografi alanı temizler) ve `GET /users/username-availability?username=` (`available` + `reason`: `invalid`/`reserved`/`taken`). Hata kodları: `username_taken` (409), `username_reserved` (400). Uygunluk denetimi yalnızca kolaylıktır; asıl güvence benzersizlik kısıtıdır. | Aynı anda iki kişinin aynı adı alması veritabanında engellenir. |
| 2026-12-03 | Profil oluşturma zorunluluğu | İlçe belirlendikten sonra kullanıcı adı ve görünen ad girilmeden uygulamaya geçilmez; yönlendirici "Profilini oluştur" ekranına gönderir. Biyografi isteğe bağlıdır. | Gönderi, yorum ve Network isteği kullanıcı adıyla gösterilir. |
| 2026-12-03 | Profil fotoğrafı | Bu maddede yükleme yok; avatar, adın baş harfini gösteren karttır. Fotoğraf yükleme `media` modülü ve nesne depolamasıyla Faz 2'nin ilk maddesinde gelir. | Depolama altyapısı henüz kurulmadı. |
| 2026-12-03 | Profil sayaçları | `GET /users/me` yanıtındaki `stats` (`engagementScore`, `postCount`, `networkCount`) ilgili modüller gelene kadar sabit 0 döner. Profilde gönderi, video ve etiketlenen sekmeleri boş durum gösterir. Hikaye şeridi ve arşivi, "Profili Paylaş", kişi keşfi, arama ve gönderi ekleme düğmeleri kendi fazlarına kadar gösterilmez. | Yanıt biçimi şimdiden sabitlenir; çalışmayan düğme gösterilmez. |
| 2026-12-03 | Profil avatarı boyutu | `CardAvatar` için `profile` boyutu 80×120'dir (2:3). Stitch'teki 80×112 (5:7) kullanılmadı. | Tasarım kuralı: avatarlar 2:3 ya da 3:4. |
| 2026-12-03 | Giriş sonrası ekran (güncelleme) | Giriş yapan kullanıcı Profilim ekranına düşer (`/`). Alt gezinme çubuğu ana akış gelene kadar (Faz 2) gösterilmez. Çıkış ve geliştirici ekranı (`/dev`, yalnızca debug derlemede) profil menüsünden açılır. Önceki "sağlık ekranına düşer" kararının yerini alır. | Kullanıcıya gösterilebilecek ilk gerçek ekran profil. |
| 2026-12-03 | Oturumdaki kullanıcı kopyası | Mobil, profil alanlarını oturumla birlikte güvenli depoda tutar; `GET /users/me` yanıtı geldikçe kullanıcı adı, ad ve biyografi güncellenir. İlçe bu yanıttan güncellenmez; yalnızca kendi akışıyla değişir. | Profil ekranı çevrimdışı ve anında açılır; yoldaki eski bir yanıt yeni bulunan ilçeyi geri almaz. |
| 2026-12-03 | Başka kullanıcının profili: uç | `GET /users/by-username/:username` (oturum gerekir). Ad büyük/küçük harfe duyarsız aranır. Bilinmeyen ad, geçersiz biçim, askıya alınmış hesap ve profili kurulmamış kullanıcı aynı yanıtı verir: `user_not_found` (404). | Hesabın var olup olmadığı ya da askıda olduğu dışarıya sızmaz. |
| 2026-12-03 | Açık profil alanları | Yanıt ayrı bir `PublicProfileDto` ile verilir: `id`, `username`, `displayName`, `bio`, `district`, `stats`. Telefon numarası ve hesap türü yer almaz. Sayaçlar ilgili modüller gelene kadar 0 döner. | Kendi profil yanıtıyla aynı sınıf kullanılırsa özel alanlar yanlışlıkla sızabilir. |
| 2026-12-03 | Profil görünürlüğü | Oturum açmış her kullanıcı, profili kurulmuş her etkin kullanıcıyı ilçeden bağımsız görebilir. Gizlilik ayarı yoktur. Engelleme Network ile birlikte Faz 3'te gelir. | Kent Duvarı ilçe bazlıdır ama kişiler ilçeler arasında bağlantı kurabilir. |
| 2026-12-03 | Başka profilde gösterilmeyenler | Network düğmesi ve bağlantı durumu, "Mesaj Gönder", ortak bağlantılar, hikaye şeridi, kişi önerileri, onay rozeti, web bağlantısı ve ⋯ menüsü kendi fazlarına kadar gösterilmez; API yanıtında bağlantı durumu yoktur. | Çalışmayan düğme gösterilmez; Network Faz 3'tedir. |
| 2026-12-03 | Profil rotası | Başka kullanıcının profili `/u/:username` adresindedir. Kendi kullanıcı adı açılırsa Profilim ekranı (geri düğmesiyle) gösterilir. Arama ve akış gelene kadar tek giriş noktası geliştirici ekranındaki "Profil aç" alanıdır (yalnızca debug derlemede). Profilim ve başka profil ekranları ortak bileşenleri (`profile_sections.dart`) kullanır. | Gönderi, yorum ve arama sonuçları ileride bu rotaya bağlanır. |
