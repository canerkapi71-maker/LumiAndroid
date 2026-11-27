# Lumi APK - GitHub Actions

## GitHub'a yükleme
1. Bu ZIP dosyasını çıkarın.
2. ZIP içindeki dosya ve klasörlerin TAMAMINI GitHub deposunun ana dizinine yükleyin.
   Önemli: `app`, `.github`, `gradle`, `settings.gradle.kts`, `build.gradle.kts` doğrudan depo ana dizininde görünmeli. Bunların üstünde ayrıca `LumiAndroid` klasörü olmamalı.
3. GitHub deposunda Actions sekmesine girin.
4. Soldan "Build Lumi APK" iş akışını açıp "Run workflow" seçin.
5. Başarılı çalışmadan sonra işlem sayfasının altındaki Artifacts bölümünden `Lumi-APK` dosyasını indirin.
6. İndirilen ZIP'i açıp `app-debug.apk` dosyasını telefona kurun.

Derleme artık sistemde kurulu rastgele Gradle yerine projedeki `gradlew` dosyasını kullanır ve Android modülünü açıkça `:app:assembleDebug` olarak hedefler.
