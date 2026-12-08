# Mecraa

GPS ile ilçe bazında çalışan, Instagram tarzı sosyal akışı yemek siparişiyle birleştiren mobil uygulama.

- Plan: [docs/plan.md](docs/plan.md)
- Kararlar: [docs/decisions.md](docs/decisions.md)
- Çalışma kuralları: [CLAUDE.md](CLAUDE.md)

## Yapı

```
apps/mobile   Flutter uygulaması (iOS, Android)
apps/api      NestJS API (TypeORM, PostgreSQL + PostGIS)
apps/admin    Yönetim paneli (Faz 7'de kurulacak)
infra         Docker Compose: PostgreSQL + PostGIS, Redis, Meilisearch, nesne depolama (RustFS)
design        Tasarım sistemi ve Stitch ekranları
docs          Plan ve kararlar
```

## Gereksinimler

- Docker ve Docker Compose v2
- Node.js 24+ ve npm
- Flutter 3.47+ (Dart 3.13+)
- iOS için Xcode, Android için Android Studio

## Kurulum

Tüm komutlar, aksi belirtilmedikçe depo kökünden çalıştırılır.

### 1. Ortam değişkenleri

```bash
cp .env.example .env
```

`.env` hem Docker Compose hem API tarafından okunur. Varsayılan portlar bilerek standart dışıdır (API 3100, PostgreSQL 5433, Redis 6380, Meilisearch 7701, nesne depolama 9100); çakışma olursa `.env` içinden değiştir.

### 2. Altyapı

```bash
docker compose --env-file .env -f infra/docker-compose.yml up -d --wait
```

Durdurmak için aynı komutu `down` ile çalıştır. Verileri de silmek için `down -v`.

### 3. API

```bash
cd apps/api
npm install
npm run migration:run
npm run geo:import      # ilçe sınırlarını yükler (973 ilçe); tekrar çalıştırılabilir
npm run search:reindex  # arama dizinlerini veritabanından baştan kurar; tekrar çalıştırılabilir
npm run start:dev
```

`npm install`, video dönüştürme için `ffmpeg-static` paketinin ffmpeg ikilisini de indirir (kurulum betiği `package.json` içindeki `allowScripts` ile onaylıdır); sisteme ayrıca ffmpeg kurmak gerekmez.

Kontrol:

```bash
curl -i http://localhost:3100/health
```

`200 {"status":"ok","database":"up"}` dönmelidir.

#### Giriş (geliştirme)

Hesap telefon numarası ve SMS koduyla açılır; giriş telefon, kullanıcı adı ya da e-posta ile şifreyle yapılır. Kayıt ve şifre yenileme kodları için geliştirme ortamında gerçek SMS gönderilmez; kod API günlüğüne yazılır:

```
[SMS] [not sent] to +905XXXXXXXXX: Mecraa doğrulama kodunuz: 123456
```

Uygulamada numarayı gir, kodu `npm run start:dev` çıktısından oku. `JWT_SECRET` en az 32 karakter olmalıdır; `.env.example` içindeki değer yalnızca yerel geliştirme içindir. Kod, giriş kilidi ve oturum süreleri `.env` içindeki `OTP_*`, `LOGIN_*`, `ACCESS_TOKEN_TTL_SECONDS` ve `REFRESH_TOKEN_TTL_DAYS` ile değişir. `NODE_ENV=production` iken gerçek bir SMS sağlayıcı bağlı değilse API açılmaz.

#### Konum (geliştirme)

Girişten sonra uygulama ilçeyi sorar. iOS simülatöründe konumu şöyle ayarlayabilirsin (örnek: Kadıköy):

```bash
xcrun simctl location booted set 40.9927,29.0237
```

Konum izni verilmezse il ve ilçe listeden seçilir. API koordinatı saklamaz; yalnızca bulunan ilçeyi kullanıcıya yazar.

#### Medya (geliştirme)

Fotoğraflar S3 uyumlu nesne depolamasında tutulur. Yerelde Docker Compose içindeki `storage` servisi (RustFS, port 9100) kullanılır; API geliştirme ortamında açılışta `S3_BUCKET` kovasını oluşturur ve herkese açık okuma izni verir. Ayarlar `.env` içindeki `S3_*` ve `MEDIA_PUBLIC_BASE_URL` değerleridir.

Uygulama fotoğrafı `MEDIA_PUBLIC_BASE_URL` adresinden indirir. Varsayılan `http://localhost:9100/mecraa-media` iOS simülatörü için doğrudur; Android emülatöründe `http://10.0.2.2:9100/mecraa-media`, fiziksel cihazda bilgisayarın yerel ağ IP'si yazılmalıdır. Testler bellek içi depolama kullanır, depolama servisine gerek duymaz.

### 4. Mobil

```bash
cd apps/mobile
flutter pub get
flutter run
```

Giriş, ilçe ve profil oluşturma adımlarından sonra uygulama Profilim ekranını açar. API'nin `/health` sonucunu, temayı ve ortak bileşenleri gösteren geliştirici ekranı debug derlemede profil menüsünden açılır. Varsayılan API adresi `http://localhost:3100`'dür (iOS simülatörü için doğru). Diğer durumlar:

```bash
# Android emülatörü
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:3100

# Fiziksel cihaz (bilgisayarın yerel ağ IP'si)
flutter run --dart-define=API_BASE_URL=http://192.168.1.10:3100
```

## Test ve analiz

```bash
# API (apps/api)
npm run lint
npm run test
npm run test:e2e      # Docker altyapısı çalışıyor olmalı

# Mobil (apps/mobile)
flutter analyze
flutter test
```

## CI

`.github/workflows/ci.yml`, `main` dalına her gönderimde ve her pull request'te çalışır:

| İş | Ne yapar |
| --- | --- |
| `api` | `npm ci`, lint, derleme, birim testleri; PostgreSQL'i `infra/docker-compose.yml` ile başlatır, migration ve e2e testlerini çalıştırır |
| `mobile` | `dart format` denetimi, `flutter analyze`, `flutter test`, Android debug APK derlemesi |
| `mobile-ios` | iOS simülatör derlemesi; yalnızca `main` dalına gönderimde |

Sürümler sabittir: Node `apps/api/.nvmrc` dosyasından, Flutter iş akışındaki `FLUTTER_VERSION` değerinden okunur. Yerel sürümü yükseltirken ikisini de güncelle.

Göndermeden önce aynı denetimleri yerelde çalıştırmak için yukarıdaki "Test ve analiz" komutlarına ek olarak:

```
cd apps/mobile && dart format --output=none --set-exit-if-changed lib test
```

## Veritabanı migration'ları

Şema yalnızca migration ile değişir (`apps/api` içinde):

```bash
npm run migration:generate -- src/database/migrations/<Ad>   # entity farkından üretir
npm run migration:create -- src/database/migrations/<Ad>     # boş migration
npm run migration:run
npm run migration:revert
npm run migration:show
```

Komutlar önce projeyi derler ve migration'ları `dist/` altından çalıştırır.
