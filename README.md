# APM Züccaciye – Android ürün/fiyat/stok uygulaması

Flutter + Firebase tabanlı, iki veya daha fazla telefonda ortak veritabanıyla çalışan Android uygulaması.

## İçindekiler
- E-posta/şifre ile giriş
- Yönetici/personel rolleri ve izinler
- Ürün adı veya barkod ile arama
- Kamera ile barkod okuma
- Ürün fotoğrafı, barkod, kategori, fiyat, indirimli fiyat ve stok
- Ürün ekleme/düzenleme/silme
- Stok giriş/çıkış hareketleri
- Personel hesabı açma, aktif/pasif yapma, ürün ve stok izinleri
- Firestore güvenlik kuralları
- GitHub Actions ile APK üretimi

## 1. Firebase projesini oluştur
1. https://console.firebase.google.com adresinden yeni proje oluştur.
2. Authentication > Sign-in method bölümünden **Email/Password** yöntemini etkinleştir.
3. Firestore Database oluştur (production mode).
4. Storage bölümünden depolama alanını etkinleştir.
5. Android uygulaması ekle. Paket adı: `com.apmdukkan.apm_zucaciye`
6. Proje kökünde terminal açıp Flutter ve FlutterFire CLI kurulu iken:
   ```bash
   dart pub global activate flutterfire_cli
   flutterfire configure
   ```
   Android platformunu seç. Komutun oluşturduğu `lib/firebase_options.dart` dosyası projeye dahil edilmelidir. Örnek dosya `lib/firebase_options.dart.example` içindedir; gerçek dosyanın yerine geçmez.
7. Firebase Console > Firestore Rules alanına `firestore.rules` içeriğini yapıştırıp yayınla.
8. Storage > Rules alanına `storage.rules` içeriğini yapıştırıp yayınla.

## 2. İlk yönetici hesabını oluştur
1. Firebase Console > Authentication > Users > Add user ile kendine bir e-posta ve şifre oluştur.
2. Oluşan kullanıcının UID değerini kopyala.
3. Firestore'da `users` koleksiyonu oluştur ve belge kimliğini UID olarak ayarla.
4. Belge alanları:
   - `name` (string): Yönetici
   - `email` (string): Firebase'de kullandığın e-posta
   - `role` (string): `admin`
   - `active` (boolean): `true`
   - `permissions` (map): `products: true`, `stock: true`
5. Artık uygulamadan bu e-posta/şifreyle giriş yapabilirsin. Yönetici, uygulama içinden personel hesabı açabilir.

## 3. Yerelde çalıştırma
Flutter SDK kurulu bilgisayarda:
```bash
flutter pub get
flutter run
```
Gerçek telefonda kamera izni sorulduğunda izin ver.

## 4. GitHub'dan APK alma
1. ZIP'i aç ve içindekileri yeni bir GitHub deposuna yükle.
2. `lib/firebase_options.dart` dosyasını FlutterFire ile oluşturup depoya ekle. Bu dosya `.gitignore` içindedir; Firebase yapılandırmasını eklemek için `git add -f lib/firebase_options.dart` kullanabilirsin.
3. GitHub deposunda Actions sekmesine gir. `Android APK` iş akışını çalıştır (veya main dalına push yap).
4. Tamamlanan çalışmanın sayfasında Artifacts bölümünden `apm-zucaciye-apk` dosyasını indir. ZIP içindeki `app-release.apk` dosyasını Android telefona kur.
5. Android kurulum sırasında tarayıcı/dosya yöneticisi için “Bilinmeyen uygulamaları yükle” izni gerekebilir.

## Önemli güvenlik ve kurulum notları
- Bu ZIP kaynak projedir; Firebase projesi ve Android APK henüz bu ortamda derlenmiş değildir.
- Firebase bağlantısı kurulmadan uygulama giriş yapamaz. Gerçek `firebase_options.dart` dosyasını üretmeden APK'yı dağıtma.
- Firestore kuralları yetkiyi sunucu tarafında da denetler. Uygulamadaki menüleri gizlemek tek başına güvenlik değildir.
- Personel hesapları Firebase Authentication'da e-posta/şifre ile oluşturulur. Uygulamada kullanıcı adı alanı yerine e-posta kullanılır.
- Firebase Storage ve Firestore ücretleri kullanım/plan limitlerine bağlı olabilir. Firebase Console'da bütçe ve kullanım uyarıları ayarla.
- İlk sürümde ürün adı araması tam ad, barkod veya kelime bazlıdır. Gelişmiş yazım hatası toleransı ve otomatik tamamlama sonraki sürüme eklenebilir.
- İlk yönetici kaydı Firebase Console'dan bir kez elle yapılır. Yönetici daha sonra uygulama içinden personel hesabı oluşturabilir.
