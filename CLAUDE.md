# Mecraa

Mecraa, GPS ile ilçe bazında çalışan, Instagram tarzı sosyal akışı yemek siparişiyle birleştiren bir mobil uygulamadır. İlk sürüm yalnızca sosyal katmanı ve Yemek servisini içerir.

Ayrıntılı plan `docs/plan.md` dosyasındadır. Bir işe başlamadan önce ilgili fazı oradan oku.

## İlk sürümün kapsamı

Kapsamda:

- Kent Duvarı (ilçedeki herkese açık akış) ve Network akışı (bağlantıların gönderileri)
- Fotoğraf, video ve metin gönderisi; beğeni, yorum, paylaşım
- Çift taraflı Network bağlantısı ve bağlantılar arası mesajlaşma
- Hikayeler (Kentin Nabzı) ve hikaye arşivi
- Etkileşim puanı
- Kişi, mekan ve gönderi araması
- Yemek: restoran sayfası, menü, sepet, kapıda ödemeli sipariş
- Restoran paneli: profil, menü, siparişler, geçmiş, finans

Kapsam dışı (istenmedikçe kod yazma, altyapı kurma):

- Diğer 10 servis: Esnaf, Çiçek, Emlak, Otomotiv, Kurye, Randevu, Konaklama, Taksi, Kariyer, Al/Sat. Menüde yalnızca "yakında" olarak görünür.
- Online ödeme (PayTR sonraki sürümde)
- Mecraa'ya ait kurye ağı ve canlı kurye takibi
- Birden fazla restorandan tek sepet

## Değişmez kurallar

Bunlar ürün kararlarıdır; kod bu kuralları her zaman korur.

- **Sepet tek restorana aittir.** Farklı restorandan ürün eklenirse kullanıcıya sepeti boşaltma onayı sorulur.
- **Ödeme kapıda yapılır:** `cash_on_delivery` ya da `card_on_delivery`. `payment_method` alanı `online` değerini de içerir ama ilk sürümde arayüzde gösterilmez ve API bu değeri reddeder.
- **Teslimatı restoran kendi kuryesiyle yapar.** Sipariş durumu restoran panelinden elle ilerler: Yeni, Hazırlanıyor, Yola çıktı, Teslim edildi. Restoran siparişi reddedebilir.
- **Kent Duvarı ilçe bazlıdır.** GPS konumu ilçeye çevrilir; gönderi ve restoran ilçe kimliğiyle saklanır. Ham GPS koordinatı saklanmaz.
- **Network bağlantısı çift taraflıdır** (istek ve kabul). Kabul edilmeden sınırsız mesajlaşma açılmaz.
- **Etkileşim puanı beğeni, yorum ve paylaşımdan hesaplanır.** Her etkileşim `engagement_events` tablosuna olay olarak yazılır; puan bu olaylardan türetilir ve yeniden hesaplanabilir. Geri alınan etkileşim puanı da geri alır.
- **Sipariş kalemleri fiyatı sipariş anındaki haliyle kopyalar.** Menü ürünü silinmez, pasife alınır.
- **Restoran, yönetim onayı olmadan sipariş alamaz.**
- **Kayıt telefon numarası ve SMS doğrulamasıyla yapılır.** Giriş telefon, kullanıcı adı ya da e-posta ile şifreyle yapılır; e-posta zorunludur. SMS kodu şifresi olan hesaba oturum açmaz, yalnızca kayıt ve şifre yenileme içindir.

Varsayım olarak işaretli kararlar (değişebilir, değişirse `docs/decisions.md` güncellenir):

- Puan ağırlıkları: beğeni 1, yorum 3, paylaşım 5; aynı kişiden aynı gönderiye tekrar sayılmaz. Ağırlıklar kodda sabit değil, yapılandırmadan okunur.
- `orders.commission_rate` alanı vardır, varsayılanı 0'dır.
- Restoran paneli ayrı uygulama değildir; kurumsal hesapta açılan bölümdür.

## Teknoloji

| Katman | Seçim |
| --- | --- |
| Mobil | Flutter; Riverpod, go_router, dio |
| Backend | NestJS modüler monolit, REST |
| Veritabanı | PostgreSQL + PostGIS |
| Önbellek ve sayaçlar | Redis |
| Arama | Meilisearch |
| Medya depolama | S3 uyumlu nesne depolama (yerelde RustFS) |
| Gerçek zamanlı | WebSocket (NestJS gateway) |
| Bildirim | Firebase Cloud Messaging |
| Yönetim paneli | Next.js |

Mikroservis, mesaj kuyruğu ya da yeni bir altyapı bileşeni ekleme; gerekiyorsa önce sor.

## Klasör yapısı

```
mecraa/
  CLAUDE.md
  docs/
    plan.md
    decisions.md
  design/
    azurea_social_design_system.md
    stitch/<ekran_adı>/code.html
  apps/
    mobile/     Flutter
    api/        NestJS
    admin/      Next.js
  infra/
    docker-compose.yml
```

Backend modülleri: `auth`, `users`, `network`, `posts`, `feed`, `engagement`, `stories`, `messaging`, `notifications`, `search`, `media`, `geo`, `restaurants`, `menu`, `orders`, `admin`.

## Komutlar

Ayrıntılı kurulum `README.md` dosyasındadır. Yerel portlar: API 3100, PostgreSQL 5433, Redis 6380, Meilisearch 7701, nesne depolama (S3 uyumlu, yerelde RustFS) 9100 (kök `.env` ile değişir).

```
# Altyapı (depo kökünden; önce: cp .env.example .env)
docker compose --env-file .env -f infra/docker-compose.yml up -d --wait
docker compose --env-file .env -f infra/docker-compose.yml down

# API (apps/api) — NestJS 12, ESM, Vitest, oxlint
npm install
npm run start:dev          # http://localhost:3100/health
npm run build
npm run lint
npm run test               # birim testleri
npm run test:e2e           # altyapı çalışıyor olmalı
npm run migration:run
npm run migration:revert
npm run migration:show
npm run migration:generate -- src/database/migrations/<Ad>
npm run migration:create -- src/database/migrations/<Ad>
npm run geo:import         # ilçe sınırlarını yükler; tekrar çalıştırılabilir
npm run search:reindex     # arama dizinlerini veritabanından baştan kurar

# Mobil (apps/mobile)
flutter pub get            # yerelleştirme dosyalarını da üretir
flutter analyze
flutter test
flutter run                # iOS simülatörü
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:3100   # Android emülatörü
```

## Kod kuralları

- Kod, değişken adları, yorumlar ve commit mesajları İngilizce; arayüz metinleri Türkçe.
- **Flutter:** Özellik bazlı klasörleme (`lib/features/<özellik>/{data,domain,presentation}`). Ortak bileşenler `lib/core/widgets` altında. Arayüz metinleri yerelleştirme dosyasından gelir, ekrana sabit yazılmaz.
- **NestJS:** Her modülde controller, service, DTO ve test bulunur. Girdi doğrulaması DTO üzerinde `class-validator` ile yapılır. Modüller birbirinin tablosuna doğrudan değil, servis üzerinden erişir.
- **Veritabanı:** Şema değişikliği yalnızca migration ile yapılır. Para tutarları kuruş cinsinden tam sayı olarak saklanır.
- **Test:** Değişmez kuralların her biri için backend testi yazılır (tek restoranlı sepet, puan geri alma, onaysız restoranın sipariş alamaması gibi).
- Yeni bir bağımlılık eklemeden önce nedenini söyle.

## Tasarım kuralları

- `design/azurea_social_design_system.md` tek doğruluk kaynağıdır: renkler (açık ve koyu), yazı stilleri, boşluklar, köşe yarıçapları, hareket süreleri.
- Renk, yazı boyutu ve boşluk değerleri yalnızca temadan alınır; ekran içinde sabit değer yazılmaz.
- Yazı tipleri: başlıklarda Wix Madefor Display, gövde ve etiketlerde Instrument Sans, sayaç ve zaman damgalarında Source Code Pro.
- Avatarlar yuvarlak değil, dikey kart biçimlidir (2:3 ya da 3:4, yuvarlatılmış köşe). Her yerde ortak `CardAvatar` bileşeni kullanılır.
- Derinlik gölgeyle değil, ton katmanları ve ince çizgilerle verilir.
- Stitch HTML dosyaları yerleşim, içerik ve durumlar için referanstır; Flutter'a satır satır çevrilmez. Bir ekrana başlamadan önce ilgili `code.html` dosyasını oku ve içindeki durumları (çekmeceler, boş durumlar, onay mesajları) listele.
- Stitch örnek verisindeki bilinen hatalar uygulamaya taşınmaz: iki restoranlı sepet, "Online Kart" seçeneği, Kadıköy akışındaki İzmir gönderisi.

## Çalışma düzeni

1. Her oturum `docs/plan.md` içindeki tek bir maddeyi hedefler. Madde dışına çıkma; ek iş gerekiyorsa öner, yapma.
2. Kod yazmadan önce uygulama planını göster ve onay bekle.
3. Önce backend ucu ve testleri, sonra Flutter ekranı.
4. Bitince testleri ve analizi çalıştır; başarısız test varken işi bitmiş sayma.
5. Yeni bir ürün ya da mimari kararı çıkarsa `docs/decisions.md` dosyasına tarihle ekle.
6. Belirsiz bir ürün kararıyla karşılaşırsan tahmin etme, sor.
