# Lumi — Kişiselleştirilmiş ve Konuşmalı İngilizce Öğrenme

Bu sürüm, mevcut Lumi 365 günlük öğrenme uygulamasının üzerine kişisel öğrenme profili ve sesli konuşma pratiği ekler.

## Yeni özellikler
- İlk açılışta öğrenme amacı seçimi: seyahat, eğitim, iş veya genel İngilizce.
- İş hedefinde meslek/alan seçimi: yazılım-bilişim, mühendislik, sağlık, satış-pazarlama, muhasebe-finans, turizm, eğitim, teknik servis, yönetim ve diğer.
- A1, A2, B1, B2 seviyesini kullanıcının kendisinin seçmesi.
- İsteğe bağlı dört soruluk seviye kontrolü; teste katılmak zorunlu değildir.
- Profil ayarlarından amaç, meslek ve seviyeyi sonradan değiştirme.
- Yeni Konuş sekmesinde Lumi ile İngilizce diyalog.
- Android mikrofon izniyle İngilizce konuşmayı tanıma; yazılı cevap alternatifi.
- Alternatif cevapları ve kısa/doğal yanıtları kabul eden konuşma değerlendirmesi, puan ve düzeltme önerisi.
- Konuşma sırasında Lumi animasyonu, İngilizce seslendirme ve Türkçe açıklama.
- Var olan dersler, hikâye, XP, rozetler, tekrar kuyruğu ve tema ayarları korunur.

## Ses ve internet notu
Lumi'nin İngilizce sesli yanıtları Android Text-to-Speech motorunu kullanır. Kullanıcının konuşmasını yazıya çevirmek için Android SpeechRecognizer kullanılır. Konuşma tanımanın çalışması cihazdaki konuşma hizmetine ve çoğu cihazda internet bağlantısına bağlıdır. Mikrofon izni ilk sesli konuşmada istenir. Mikrofon kullanılamazsa kullanıcı yazılı cevap verebilir.

## Kurulum / APK üretme
Bu ZIP Android Studio / Gradle kaynak projesidir; doğrudan APK değildir.

1. ZIP'i çıkar.
2. Android Studio'da `lumi_src` klasörünü aç.
3. Gradle senkronizasyonunun tamamlanmasını bekle.
4. `Build > Build Bundle(s) / APK(s) > Build APK(s)` seç.
5. APK genellikle `app/build/outputs/apk/debug/app-debug.apk` konumunda oluşur.

Alternatif olarak projeyi GitHub'a yükleyip `.github/workflows/build-apk.yml` içindeki **Build Lumi APK** iş akışını çalıştırabilirsin. Oluşan APK, Actions sayfasındaki Artifacts bölümünden indirilir.

## Test notu
JavaScript kaynak kontrolü yapıldı. Bu çalışma ortamında Gradle dağıtım sunucusuna erişim olmadığı için Android APK derlemesi burada doğrulanamadı. Gerçek cihazda özellikle Android mikrofon izni, SpeechRecognizer sağlayıcısı, TTS İngilizce ses paketi ve farklı Android sürümleri test edilmelidir.
