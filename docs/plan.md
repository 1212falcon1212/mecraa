# Mecraa — İlk Sürüm Proje Planı

> 3 Aralık 2026 · Sahin. Kaynak: aynı klasördeki `Mecraa — İlk Sürüm Proje Planı.pdf`. Bu dosya PDF'in Markdown aktarımıdır; ikisi ayrışırsa bu dosya güncel kabul edilir.

## Özet

Mecraa, GPS ile ilçe bazında çalışan, Instagram tarzı bir sosyal akışı yemek siparişiyle birleştiren bir Flutter mobil uygulamasıdır. İlk sürüm yalnızca sosyal katmanı ve Yemek servisini içerir; 13 Stitch ekranının tamamı bu kapsama girer.

### İlk sürümde var

- Kent Duvarı (ilçedeki herkese açık akış) ve Network akışı (bağlantıların gönderileri)
- Fotoğraf, video ve metin gönderisi; beğeni, yorum, paylaşım
- Çift taraflı Network bağlantısı ve bağlantılar arası mesajlaşma
- Hikayeler (Kentin Nabzı) ve hikaye arşivi
- Etkileşim puanı
- Kişi, mekan ve gönderi araması
- Yemek: restoran sayfası, menü, tek restoranlı sepet, kapıda ödemeli sipariş
- Restoran paneli: profil, menü, siparişler, geçmiş, finans

### İlk sürümde yok

- Diğer 10 servis (Esnaf, Çiçek, Emlak, Otomotiv, Kurye, Randevu, Konaklama, Taksi, Kariyer, Al/Sat); menüde "yakında" olarak durur
- Online ödeme (PayTR sonraki sürümde)
- Mecraa'ya ait kurye ağı ve canlı kurye takibi
- Birden fazla restorandan tek sepet

## Kararlar

Altı karar kesin, beşi varsayım, üçü hâlâ açık. Güncel durum için `decisions.md` dosyasına bak.

| Konu | Karar | Durum |
| --- | --- | --- |
| Platform | Flutter mobil uygulama | Kesin |
| Kent Duvarı kapsamı | GPS konumuna göre | Kesin |
| Etkileşim puanı girdileri | Beğeni, yorum, paylaşım | Kesin |
| Sepet | Tek restoran; farklı restorandan ürün eklenince sepeti boşaltma onayı | Kesin |
| Teslimat | Restoranın kendi kuryesi, dış entegrasyon yok | Kesin |
| Ödeme | Kapıda kart ve kapıda nakit; PayTR sonra | Kesin |
| GPS eşleme | Konum ilçeye çevrilir, gönderi ilçe kimliğiyle saklanır (yarıçap değil) | Varsayım |
| Puan formülü | Ağırlıklı: beğeni 1, yorum 3, paylaşım 5; aynı kişiden tekrar sayılmaz | Varsayım |
| Backend | NestJS modüler monolit, PostgreSQL | Varsayım |
| Restoran paneli | Ayrı uygulama değil, kurumsal hesapta açılan bölüm | Varsayım |
| Kayıt | Telefon numarası ve SMS doğrulama zorunlu | Varsayım |
| Komisyon | İlk sürümde alınacak mı, ücretsiz mi başlanacak | Açık |
| Puanın faydası | Puan kullanıcıya ne kazandıracak (öne çıkma, rozet, indirim) | Açık |
| Pilot bölge | Hangi ilçe ya da ilçelerle açılacak | Açık |

Komisyon kararı beklenirken sipariş kaydına komisyon oranı alanı eklenir ve varsayılanı sıfır tutulur. Böylece karar ne olursa olsun şema değişmez.

## Ekran envanteri

Stitch paketindeki 13 ekranın her biri bir Flutter ekranına ve bir backend modülüne karşılık gelir. Dosyalar `design/stitch/<klasör>/code.html` altındadır.

| Stitch klasörü | Ekran | Backend modülü | Faz |
| --- | --- | --- | --- |
| `mecraa_profilim` | Kendi profilim | users | 1 |
| `mecraa_profil` | Başka kullanıcının profili | users, network | 1 |
| `mecraa_anasayfa` | Anasayfa: Kent Duvarı ve Network sekmeleri, bildirimler | feed, notifications | 2 |
| `mecraa_g_nderi_olu_tur` | Gönderi oluştur (fotoğraf, video, metin) | posts, media | 2 |
| `mecraa_kent_duvar` | Kent Duvarı tam ekran dikey akış | feed | 2 |
| `mecraa_mesaj_listesi` | Mesaj listesi | messaging | 3 |
| `mecraa_mesajlar` | Sohbet ekranı | messaging | 3 |
| `mecraa_kentin_nabz` | Hikaye görüntüleyici | stories | 4 |
| `mecraa_arama` | Arama (kişi, mekan, gönderi) | search | 4 |
| `mecraa_yemek` | Yemek: restoran listesi ve restoran gönderileri | restaurants, feed | 5 |
| `mecraa_restoran` | Restoran sayfası: menü, gönderiler, yorumlar | restaurants, menu | 5 |
| `mecraa_sipari_sepeti` | Sepet, teslimat ve ödeme, onay | orders | 5 |
| `mecraa_restoran_paneli` | Restoran paneli | restaurants, menu, orders | 6 |

### Tasarımda düzeltilecekler

- Sepetim çekmecesinde iki restorandan ürün var (Basta! Street Food ve Montag Coffee); tek restorana indirilmeli.
- Sepetteki "Online Kart" seçeneği ve paneldeki "Online Ödeme" filtresi ilk sürümde gizlenmeli.
- Konum Kadıköy iken Kent Duvarı'nda "Soulmate Coffe, İzmir" gönderisi görünüyor; örnek veri ilçeyle tutarlı olmalı.
- Gönderilerdeki bağlantı düğmesi anasayfada "UnNetwork", Kent Duvarı'nda "Network" yazıyor; durumlar (bağlı değil, istek gönderildi, bağlı) ve etiketleri netleşmeli.
- Tasarım sistemi dosyası `components/` klasörüne atıf yapıyor ama pakette bu klasör yok; Stitch'ten ayrıca dışa aktarılmalı.

### Tasarımı eksik ekranlar

- Kayıt, giriş ve SMS doğrulama
- Konum izni ve konum kapalıyken gösterilecek durum
- Siparişlerim ve sipariş durumu takibi (müşteri tarafı)
- Adres ekleme ve düzenleme
- Restoran başvurusu ve kurumsal hesaba geçiş
- Ayarlar, şikayet et ve engelle (Apple ve Google, kullanıcı içeriği olan uygulamalarda bunları ister)
- Yönetim paneli: restoran onayı, şikayet inceleme, kullanıcı kapatma

## Mimari ve teknoloji

Tek Flutter uygulaması, tek NestJS backend ve tek PostgreSQL veritabanı yeterlidir; mikroservise ilk sürümde gerek yok.

| Katman | Seçim | Neden |
| --- | --- | --- |
| Mobil | Flutter; Riverpod, go_router, dio | iOS ve Android tek kod tabanı |
| Backend | NestJS modüler monolit, REST | Modül sınırları net, tek dağıtım |
| Veritabanı | PostgreSQL + PostGIS | GPS noktasını ilçe sınırına eşlemek için |
| Önbellek ve sayaçlar | Redis | Akış önbelleği, beğeni ve yorum sayaçları, puan |
| Arama | Meilisearch | Kişi, mekan ve gönderi araması |
| Gerçek zamanlı | WebSocket (NestJS gateway) | Mesajlaşma ve sipariş durumu |
| Bildirim | Firebase Cloud Messaging | Bağlantı isteği, beğeni, yorum, yeni sipariş |
| Fotoğraf | S3 uyumlu depolama + CDN | VPS diskini ve bant genişliğini korur |
| Video | İlk sürümde API içinde `ffmpeg` (720p MP4 + kapak); `VideoProcessor` arayüzüyle yönetilen servise geçilebilir | 2026-12-04 kararı (`docs/decisions.md`); yük artarsa yönetilen servis |
| SMS | Bir SMS sağlayıcısı | Telefon doğrulama; ilk sürümdeki tek zorunlu dış servis |
| Yönetim paneli | Next.js, küçük bir web arayüzü | Restoran onayı ve şikayet inceleme |

### Backend modülleri

`auth`, `users`, `network`, `posts`, `feed`, `engagement`, `stories`, `messaging`, `notifications`, `search`, `media`, `geo`, `restaurants`, `menu`, `orders`, `admin`.

### Kritik akışlar

- **Kent Duvarı:** Uygulama GPS konumunu gönderir, `geo` modülü ilçeyi bulur, akış o ilçenin herkese açık gönderilerini yeniden eskiye sıralar. Gönderi oluşturulurken ilçe kimliği gönderiye yazılır.
- **Etkileşim puanı:** Her beğeni, yorum ve paylaşım bir olay kaydı düşer; puan bu kayıtlardan hesaplanır ve kullanıcıda saklanır. Geri alınan beğeni puanı da geri alır.
- **Sipariş:** Müşteri onaylar, restoran paneline anlık düşer, restoran durumu elle ilerletir (Yeni, Hazırlanıyor, Yola çıktı, Teslim edildi), müşteri her adımda bildirim alır.

## Veri modeli

Ana tablolar modül bazında aşağıdadır; son sütun o modülde kodun mutlaka koruması gereken kuraldır.

| Modül | Tablolar | Kritik kural |
| --- | --- | --- |
| Kimlik | `users`, `devices`, `otp_codes` | Telefon numarası tekildir; hesap tipi bireysel ya da kurumsal |
| Konum | `districts` (PostGIS sınırları) | Her gönderi ve restoran bir ilçeye bağlıdır |
| Network | `connections` (istek, kabul, ret), `blocks` | Bağlantı çift taraflıdır; kabul edilmeden sınırsız mesaj yok |
| Gönderi | `posts`, `post_media`, `hashtags`, `places` | Görünürlük: herkese açık ya da yalnızca networklerim |
| Etkileşim | `likes`, `comments`, `shares`, `engagement_events` | Kullanıcı başına gönderi başına tek beğeni; puan olaylardan türetilir |
| Hikaye | `stories`, `story_views`, `story_archive` | Hikaye 24 saat görünür; arşiv sınırı tasarımda 10 |
| Mesaj | `conversations`, `messages` | Gönderi ve hikaye paylaşımı mesaj tipi olarak saklanır |
| Bildirim | `notifications` | Okundu durumu ve FCM gönderim kaydı |
| Restoran | `restaurants`, `restaurant_hours`, `reviews` | Restoran bir kurumsal kullanıcıya bağlıdır; yönetim onayı olmadan sipariş alamaz |
| Menü | `menu_categories`, `menu_items` | Ürün pasife alınabilir, silinmez (geçmiş siparişler bozulmasın) |
| Sipariş | `carts`, `cart_items`, `orders`, `order_items`, `order_status_history`, `addresses` | Sepet tek restorana aittir; sipariş kalemleri fiyatı sipariş anındaki haliyle kopyalar |
| Moderasyon | `reports`, `admin_actions` | Şikayet edilen içerik incelenene kadar kayıt altında kalır |

Sipariş tablosunda `payment_method` alanı `cash_on_delivery`, `card_on_delivery` ve `online` değerlerini baştan içerir; `commission_rate` alanı varsayılan sıfırla durur.

## Fazlar

İş sekiz faza bölündü; her madde tek bir Claude Code oturumunda bitecek büyüklüktedir. Sıra bağımlılığa göredir: bir faz bitmeden sonraki başlamaz.

### Faz 0 — Kurulum

- [x] Monorepo, Flutter ve NestJS iskeleti, Docker Compose (PostgreSQL + PostGIS, Redis, Meilisearch)
- [x] Azurea tasarım belirteçlerinden Flutter teması: renkler (açık ve koyu), yazı stilleri, köşe yarıçapları, boşluklar
- [x] Ortak bileşenler: kart biçimli avatar, düğmeler, gönderi kartı, alt gezinme, Mecraa Servisleri çekmecesi
- [x] CI: analiz, test ve derleme

**Bitiş ölçütü:** Uygulama açılır, tema ve ortak bileşenler örnek bir ekranda görünür, backend sağlık ucu yanıt verir.

### Faz 1 — Kimlik ve profil

- [x] Telefonla kayıt, SMS doğrulama, oturum (erişim ve yenileme belirteci)
- [x] Konum izni, GPS'ten ilçe bulma, ilçe verisinin yüklenmesi
- [x] Kendi profilim ve profil düzenleme
- [x] Başka kullanıcının profili

**Bitiş ölçütü:** Yeni kullanıcı kayıt olur, ilçesi doğru görünür, profilini düzenler.

### Faz 2 — Gönderi ve akış

- [x] Fotoğraf ve metin gönderisi, mekan etiketi, görünürlük seçimi
- [x] Profil fotoğrafı yükleme (`media` modülü üzerinden; `CardAvatar` fotoğrafı gösterir)
- [x] Video gönderisi: yükleme, dönüştürme, oynatma
- [x] Kent Duvarı ve Network akışı, sayfalama, tam ekran dikey akış
- [x] Beğeni, yorum, paylaşım (Network'e gönder; paylaşım kaydı ve puanı var, alıcıya mesaj olarak iletimi Faz 3'te)
- [x] Etkileşim puanı hesabı ve profilde gösterimi

**Bitiş ölçütü:** İki test kullanıcısı aynı ilçede birbirinin gönderisini görür, etkileşim puanı doğru artar ve geri alınır.

### Faz 3 — Network, mesaj, bildirim

- [x] Bağlantı isteği, kabul, ret, bağlantıyı kaldırma, engelleme (istek, kabul, ret, geri çekme ve kaldırma Faz 2'de yapıldı; engelleme profildeki menüden yapılır)
- [x] Mesaj listesi ve sohbet (WebSocket), gönderi ve hikaye paylaşımı
  - [x] A: mesaj listesi, sohbet, anlık iletim, gönderi paylaşımının mesaja dönüşmesi, sohbeti kendi tarafında silme
  - [x] B: istek kutusu ekranı (kabul, sil, engelle), fotoğraf ve video mesajı, tek gösterimlik medya
  - [x] C: çevrimiçi durumu ve kapatma ayarı, "Aktif Networkler" şeridi
  - Hikaye paylaşımı Faz 4'te hikayelerle açılır. GIF ve çıkartma sonraki sürümdedir.
- [ ] Bildirim merkezi ve anlık bildirimler
  - [x] A: bildirim merkezi (bağlantı isteği, kabul, beğeni, yorum, paylaşım), gruplanmış beğeniler, okunmamış noktası, canlı güncelleme
  - [x] B: tür bazında bildirim tercihleri, cihaz belirteci kaydı, push kararı (sahte göndericiyle)
  - [ ] C: gerçek push (FCM); Firebase projesi ve yapılandırma dosyaları bekleniyor

**Bitiş ölçütü:** İstek kabul edilince iki taraf anlık mesajlaşır, uygulama kapalıyken bildirim gelir.

### Faz 4 öncesi ekler

- [x] Şifreli giriş ve kayıt: telefon, kullanıcı adı ya da e-posta + şifreyle giriş; telefon SMS koduyla doğrulanan kayıt (ad, kullanıcı adı, e-posta, şifre); SMS koduyla şifre yenileme
  - E-posta doğrulaması mail sağlayıcısı gelince eklenir (`users.email_verified_at` hazır).
- [x] Profilde bağlantı listesi: Network sayısına basınca liste, kendi listende bağlantıyı çıkarma; listeyi yalnızca kişinin kendisi ve bağlantıları görür

### Faz 4 — Hikaye ve arama

- [x] Hikaye oluşturma, görüntüleyici, yanıt, arşiv
  - [x] A: fotoğraf ya da video hikayesi paylaşma (açıklama, mekan, görünürlük), ana sayfada hikaye şeridi, tam ekran görüntüleyici, kendi hikayeni silme
  - [x] B: görenler (sayı ve liste), hikayeye yanıt ve kalp (mesaj olarak), sohbette hikaye önizlemesi
  - [x] C: arşiv (elle, en çok 10, yalnızca sahibine görünür) ve profilde "Son Hikayeler" / "Hikaye Arşivi"
  - Süresi dolan, arşive alınmamış hikayelerin dosyaları şimdilik depoda kalır; temizliği Faz 7'de ele alınır.
- [x] Meilisearch dizinleri ve arama ekranı

**Bitiş ölçütü:** Hikaye 24 saat sonra akıştan düşer; arama kişi, mekan ve gönderi döndürür.

### Faz 5 — Yemek (müşteri tarafı)

- [ ] Restoran listesi, mutfak filtreleri, restoran gönderileri
- [ ] Restoran sayfası: menü, kategoriler, yorumlar ve puan
- [ ] Tek restoranlı sepet, adres, ödeme yöntemi, sipariş onayı
- [ ] Siparişlerim ve sipariş durumu takibi

**Bitiş ölçütü:** Müşteri sipariş verir, durum değişikliklerini anlık görür, ikinci restorandan ürün eklerken uyarı alır.

### Faz 6 — Restoran paneli

- [ ] Restoran başvurusu, kurumsal hesap, profil ve vitrin
- [ ] Menü ve kategori yönetimi
- [ ] Aktif siparişler, durum ilerletme, reddetme
- [ ] Geçmiş siparişler ve finans (ciro, ödeme yöntemine göre döküm)

**Bitiş ölçütü:** Bir restoran başvurudan ilk siparişi teslim etmeye kadar tüm akışı panelden tamamlar.

### Faz 7 — Moderasyon ve yayın

- [ ] Şikayet et, engellenenler listesi ekranı, yönetim paneli (restoran onayı, şikayet inceleme) (engelleme Faz 3'te yapıldı; `GET /network/blocks` ucu hazır)
- [ ] Hız sınırlama, sahte sipariş önlemleri, hata izleme
- [ ] Gizlilik politikası, KVKK aydınlatma metni, hesap silme
- [ ] App Store ve Google Play başvurusu, pilot ilçede kapalı test

**Bitiş ölçütü:** Uygulama iki mağazada onaylanır, pilot ilçede gerçek restoranla ilk sipariş tamamlanır.

## Claude Code çalışma düzeni

Tasarım dosyaları repoya girer ve her oturum tek bir ekranı ya da tek bir modülü hedefler. Repo yapısı ve kurallar `CLAUDE.md` dosyasındadır.

### Tasarım dosyalarının kullanımı

- Stitch çıktısı HTML'dir, Flutter'a doğrudan çevrilmez. Yerleşim, içerik ve durumlar için referanstır; ölçüler tasarım sistemindeki belirteçlerden gelir.
- Tasarım sistemi dosyası tek doğruluk kaynağıdır: renkler (açık ve koyu), Wix Madefor Display, Instrument Sans ve Source Code Pro yazı tipleri, 4 ve 8 piksellik boşluk ritmi, köşe yarıçapları, hareket süreleri.
- Avatarlar yuvarlak değil, dikey kart biçimlidir (2:3 ya da 3:4). Ortak bileşen olarak bir kez yazılır.
- Her HTML dosyası birden fazla durumu içerir (çekmeceler, boş durumlar, onay mesajları). Oturum başında önce bu durumlar listelenir.

### Oturum düzeni

1. Fazlar bölümünden tek bir madde seç.
2. Plan modunda başla: ilgili Stitch dosyasını ve veri modelini okut, uygulama planını onayla.
3. Önce backend ucu ve testleri, sonra Flutter ekranı yazılsın.
4. Bitince testleri çalıştır, ekranı Stitch tasarımıyla yan yana karşılaştır, commit at.
5. Yeni bir karar çıktıysa `docs/decisions.md` dosyasına ekle.

## Riskler

En büyük risk teknik değil: sosyal ağ ve iki taraflı pazaryeri aynı anda boş başlar. Tek ilçeyle açmak ve restoranları yayından önce içeri almak bu yüzden planın parçasıdır.

| Risk | Etki | Önlem |
| --- | --- | --- |
| Boş başlangıç | Kullanıcı gelir, akış ve restoran listesi boştur, geri dönmez | Tek pilot ilçe; yayından önce restoranlar kaydedilir ve gönderi paylaşır |
| Sahte sipariş | Kapıda ödemede asılsız sipariş restoranı zarara sokar | SMS doğrulama, restorana reddetme ve engelleme yetkisi, yeni hesaplara sipariş sınırı |
| Video maliyeti | Depolama ve bant genişliği kullanıcıyla birlikte büyür | Süre ve boyut sınırı, yönetilen video servisi, yüklemede sıkıştırma |
| Puan manipülasyonu | Karşılıklı beğeni ve yorumla puan şişirilir | Aynı kişiden tekrar sayılmaz, günlük üst sınır, olay kaydından yeniden hesaplanabilir puan |
| Mağaza reddi | Şikayet ve engelleme yoksa uygulama onaylanmaz | Faz 7'de şikayet, engelleme, hesap silme ve yönetim paneli |
| Konum izni verilmezse | Kent Duvarı çalışmaz | İlçeyi elle seçme seçeneği |
| Kapsam kayması | 10 ek servis ilk sürümü geciktirir | Servisler menüde "yakında" kalır, kapsam dışı liste CLAUDE.md'de durur |
| KVKK | Konum ve telefon kişisel veridir | Aydınlatma metni, açık rıza, yalnızca ilçe düzeyinde konum saklama |
