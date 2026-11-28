# APM Züccaciye Android

Firebase Spark ücretsiz planıyla çalışacak Android satış, stok ve cari takip uygulaması.

## Özellikler
- E-posta/şifre ile Firebase Authentication girişi
- Yönetici tarafından personel hesabı oluşturma ve ayrı ayrı yetkilendirme
- Fotoğrafsız ürün kartları, barkod ve ürün arama
- Kamera ile barkod okutma, okutma sesi ve titreşim
- Nakit / kart / veresiye satış, sepet ve satış anında stok düşümü
- Cari hesap, veresiye borçlandırma, kısmi ödeme alma ve hesap hareketleri
- Günlük / haftalık / aylık / tüm zamanlar satış özeti, en çok satan ürünler, stok ve cari borç özeti
- PDF rapor ve cari ekstre oluşturup telefonun paylaşım menüsüyle WhatsApp dahil uygulamalara gönderme

## Firebase kurulumu
1. Firebase Authentication içinde Email/Password sağlayıcısını etkinleştirin.
2. Firestore Database oluşturun.
3. Firestore > Rules bölümüne `firestore.rules` içeriğini yayınlayın.
4. İlk yönetici kullanıcısını Authentication > Users bölümünden oluşturun.
5. Firestore `users` koleksiyonunda belge kimliği olarak yöneticinin Auth UID'sini kullanın. Alanlar:
   - `name`: yönetici adı (string)
   - `email`: yönetici e-postası (string)
   - `role`: `admin` (string)
   - `active`: `true` (boolean)
   - `permissions`: boş map `{}`
6. Storage etkinleştirmeyin; uygulama Storage kullanmaz ve ürün fotoğrafı içermez.

## GitHub'dan APK oluşturma
Projeyi GitHub deposunun kök dizinine yükleyin. `main` dalına push yapınca veya Actions > Android APK > Run workflow ile APK derlenir. APK, başarılı işlemde `apm-zucaciye-apk` adlı Artifact olarak indirilir.

## Önemli notlar
- Personel oluşturma işlemi Firebase istemci SDK'sıyla ayrı bir Auth uygulaması üzerinden yapılır. Üretim ortamında en güvenli personel açma yöntemi Admin SDK kullanan güvenilir bir sunucu/Cloud Function'dır. Spark planında sunucu tarafı yetkili hesap oluşturma özelliği ayrıca yapılandırılmalıdır.
- Firestore güvenlik kuralları yönetici/personel izinlerini kontrol eder. Kuralları Firebase Console'a yayınlamadan yeni koleksiyonlar kullanılamaz.
- PDF dosyaları cihazda hazırlanır ve sistem paylaşım menüsü açılır; WhatsApp'a otomatik gönderim yapılmaz.
