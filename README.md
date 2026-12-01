# İşletmem Android

Firebase Spark ücretsiz planıyla çalışan Android satış, stok ve cari takip uygulaması.

## Mevcut özellikler
- E-posta/şifre ile Firebase Authentication girişi
- Yönetici tarafından personel hesabı oluşturma ve yetkilendirme
- Ürün kartları, barkod ve ürün arama
- Kamera ile barkod okutma
- Nakit / kart / veresiye satış, sepet ve satış anında stok düşümü
- Cari hesap, veresiye borçlandırma, kısmi ödeme ve hesap hareketleri
- Satış, stok ve cari raporları; PDF dışa aktarma

## Firebase
Mevcut Firebase projesinin `google-services.json` ve `lib/firebase_options.dart` dosyaları korunmuştur. Authentication içinde Email/Password açık olmalıdır. Storage kullanılmaz.

## APK
GitHub deposunun köküne proje içeriğini yükleyin. `main` dalına push yapınca veya Actions içinden `İşletmem Android APK` iş akışını çalıştırınca `isletmem-apk` artifact'i oluşturulur.

## Önemli geçiş notu
Bu paket marka adını ve APK iş akışı etiketlerini İşletmem olarak günceller. Çoklu işletme veri izolasyonu, KAPI kodları, mevcut Firestore kayıtlarının KAPI-001'e taşınması ve merkez işletme oluşturma ekranı henüz bu pakette uygulanmış değildir. Bu nedenle bu paketi çoklu işletme sürümü olarak müşterilere dağıtmayın. Mevcut Firebase Android paket kimliği, mevcut Firebase bağlantısı bozulmasın diye değiştirilmemiştir.
