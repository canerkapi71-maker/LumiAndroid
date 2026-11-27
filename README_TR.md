# Lumi · 365 Gün İngilizce — Android projesi

Bu proje, kullanıcının gönderdiği `index(1).html` içindeki Lumi arayüzünü, dersleri ve ilerleme yapısını uygulama içinde yerel olarak açar. Seslendirme ise WebView/uzak ses sunucusu yerine Android'in yerel `TextToSpeech` motoruna aktarılmıştır.

## Gerekenler
- Android Studio (Android SDK Platform 35 ve Build Tools kurulmalı)
- JDK 17 (Android Studio'nun gömülü JDK'sı kullanılabilir)
- İlk derlemede internet (Gradle ve Android Gradle Plugin indirmeleri için)

## APK oluşturma — Windows
1. ZIP'i klasöre çıkarın.
2. Android Studio'yu açın ve `LumiAndroid` klasörünü **Open** ile seçin.
3. Gradle senkronizasyonunun bitmesini bekleyin; SDK 35 eksikse Android Studio'nun kurmasına izin verin.
4. Terminalde proje klasöründe şu komutu çalıştırın:

   `gradlew.bat assembleDebug`

5. APK şu konumda oluşur:

   `app\build\outputs\apk\debug\app-debug.apk`

Android Studio'da Build > Build Bundle(s) / APK(s) > Build APK(s) seçeneği de kullanılabilir.

## Seslendirmeyi etkinleştirme
- Uygulama seslendirmeyi Android'in İngilizce (ABD) TTS motoruyla yapar; Lumi için harici ses sunucusuna bağlanmaz.
- Telefonda İngilizce ses verisi kurulu değilse uygulama kurulum ekranını açmayı teklif eder.
- Gerekirse Ayarlar > Ek ayarlar / Erişilebilirlik > Metin okuma çıkışı bölümünden Google Metin Okuma motorunu seçip İngilizce (ABD) sesini indirin.
- Ses paketi indirildikten sonra seslendirme internet olmadan da çalışabilir. Bazı TTS motorları seçilen ses için çevrim içi ses kullanabilir; çevrim dışı çalışması için indirilebilir/offline İngilizce ses seçilmelidir.

## Teknik not
Arayüz HTML olarak uygulamanın `assets` klasörüne gömülüdür; bu bir web sitesini uzaktan açan WebView değildir. Android APK, yerel Activity, yerel dosyalar ve Android TTS köprüsü içerir. Arayüzün tamamını Kotlin Compose ile sıfırdan yeniden yazmak ayrı ve daha büyük bir projedir.
