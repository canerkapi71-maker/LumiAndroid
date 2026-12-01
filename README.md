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
