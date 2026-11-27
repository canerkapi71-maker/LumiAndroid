# Lumi 2.0 — 365 Günlük İngilizce Öğrenme Uygulaması

Lumi, Android WebView tabanlı ve çevrimdışı ders içeriğiyle çalışan bir İngilizce öğrenme uygulamasıdır. Bu sürümde günlük ders üretimi, A1–B2 müfredat akışı ve tekrar sistemi genişletilmiştir.

## Eğitim yapısı
- 12 ünite ve 365 günlük öğrenme yolu
- A1, A2, B1 ve B2 seviyelerinde kademeli ilerleme
- Her gün farklı konu başlığı ve yeni kelime hedefi
- Günlük kelime, örnek cümle, çeviri, kelime sıralama ve eşleştirme egzersizleri
- Haftalık aralıklı tekrar ve ünite sonu değerlendirmeleri
- Yanlış cevapların tekrar kuyruğuna alınması
- XP, günlük hedef, seri, rozet ve öğrenme yolu
- Android yerel metin seslendirme (TTS) desteği

## Derleme
GitHub Actions, `gradle :app:assembleDebug` komutuyla APK üretir.

## Yayın öncesi kontrol listesi
Bu ZIP kaynak kodudur; mağazaya yayınlamadan önce gerçek cihazlarda test yapılmalıdır. Özellikle farklı Android sürümleri, ekran boyutları, çevrimdışı çalışma, TTS motoru, erişilebilirlik, veri yedekleme ve gizlilik metinleri kontrol edilmelidir. Google Play için imzalı release APK/AAB, uygulama kimliği, ikon, ekran görüntüleri, içerik derecelendirmesi ve gizlilik politikası ayrıca hazırlanmalıdır.
