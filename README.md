# İşletmem – Çoklu İşletme Yönetimi

Flutter + Firebase Authentication + Cloud Firestore. İşletmeler `businesses/{businessId}` altında ayrılır. İşletme kodları KAPI-001, KAPI-002 ... şeklindedir.

Kurulum ve eski verilerin taşınması için `FIREBASE_KURULUM.txt` dosyasını okuyun. Eski kök koleksiyonlar otomatik taşınmaz; yedek almadan eski kayıtları silmeyin.


## Eklenen modüller (İşletmem güncellemesi)
- Gelişmiş ana sayfa: günlük ciro/kâr, aylık gelir-gider ve kritik stok özeti.
- Gelir-gider ve kasa: businesses/{businessId}/cash_transactions koleksiyonu.
- Personel devam: businesses/{businessId}/attendance koleksiyonu.
- Raporlama: mevcut PDF raporuna ek olarak Excel satış dışa aktarımı.
- Stok ekranında minimum stok ve son kullanma tarihi alanları varsa gösterilir; minimum stok yoksa varsayılan eşik 5'tir.

Firebase Console > Firestore Rules bölümünde güncellenmiş firestore.rules dosyasını yayınlamadan yeni modüller veri yazamaz/okuyamaz. Eski koleksiyonlar ve mevcut businessId yapısı değiştirilmemiştir.

## Çevrimdışı çalışma
- Android Firestore kalıcı önbelleği etkinleştirildi. Daha önce cihazda görüntülenen Firestore kayıtları çevrimdışı açılabilir.
- Ürün, satış, stok hareketi, cari ödeme ve gelir-gider gibi Firestore yazmaları yerel kuyruğa alınır; bağlantı geldiğinde Firestore bunları otomatik senkronize eder.
- Satış/stok/cari ödeme işlemleri çevrimdışı kullanılabilsin diye transaction yerine yerel önbellekten okuma + batch yazma kullanır.
- İlk oturum açma ve işletme/kullanıcı yetkilendirmesinin cihaza indirilmesi için internet gerekir. Sonraki açılışlarda Firebase oturumu cihazda duruyorsa internet olmadan uygulama açılır.
- Uygulamayı çevrimdışı kullanmadan önce internet varken giriş yapın ve Ürünler, Stok, Cari, Kasa gibi kullanacağınız modülleri açarak verilerin cihaz önbelleğine alınmasını sağlayın. Uygulamadan çıkış yapmayın; çıkış Firebase oturumunu kapatır.
- Çevrimdışı farklı cihazlarda eşzamanlı stok işlemi yapılırsa stok çakışması yaşanabilir. Tek cihaz çevrimdışı kullanım için uygundur; bağlantı gelince bekleyen yazmalar gönderilir.

## Çevrimdışı kilit açma
- Uygulamaya internet varken Firebase hesabıyla en az bir kez giriş yapılmalıdır.
- Ana ekrandaki kilit simgesi Firebase oturumunu kapatmaz; uygulamayı cihazdaki güvenli yerel şifre doğrulamasıyla kilitler.
- İnternet yokken aynı şifreyle kilit açılabilir. Firebase oturumu korunur; Firestore'un yerel önbelleğe aldığı veriler kullanılabilir ve bekleyen yazmalar bağlantı gelince gönderilir.
- Android uygulamasını kaldırmak veya uygulama verilerini temizlemek yerel kimlik bilgisini ve Firestore önbelleğini silebilir. Tamamen çıkış yapıldıysa yeniden giriş için internet gerekir.
