# APM Züccaciye – Çoklu İşletme

Flutter + Firebase Authentication + Cloud Firestore tabanlı Android uygulaması.

## Çoklu işletme mimarisi
- APM merkez yöneticisi işletme kaydı açar.
- Her işletmenin ayrı businessId değeri bulunur.
- Yönetici ve personel hesapları Firebase Authentication e-posta/şifre ile giriş yapar.
- Ürün, stok hareketi, satış, cari ve cari işlem verileri `businesses/{businessId}/` altında tutulur.
- Firestore Rules işletme sınırını ve rol/yetki kontrollerini sunucu tarafında uygular.
- APM merkez yöneticisi işletmeleri aktif/pasif yapabilir.
- İşletme yöneticisi personel hesabı oluşturabilir ve modül izinlerini düzenleyebilir.

## Ücretsiz Firebase kurulumu
`FIREBASE_KURULUM.txt` dosyasındaki adımları izleyin. Proje Firebase Spark planında çalışacak şekilde Cloud Functions ve Firebase Storage kullanmaz. Ücretsiz kota sınırları geçerlidir.

## Android APK
GitHub Actions > Android APK > Run workflow. Başarılı çalışmadan sonra `apm-zucaciye-apk` artifact'ini indirin.
