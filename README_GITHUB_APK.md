# Lumi APK'yi GitHub üzerinden oluşturma

1. GitHub'da **New repository** ile boş bir depo oluştur.
2. Depoyu oluştururken README, .gitignore veya lisans ekleme; boş bırak.
3. Bu ZIP'i bilgisayarında çıkar.
4. İçindeki `Lumi` klasörünün tüm içeriğini ( `.github` klasörü dahil) GitHub deposuna yükle. `app`, `gradle`, `build.gradle.kts`, `settings.gradle.kts` gibi dosyalar depo ana dizininde görünmeli.
5. GitHub deposunda **Actions** sekmesine gir.
6. Soldan **Build Lumi APK** iş akışını seç ve **Run workflow** düğmesine bas. (main/master'a dosya gönderince de otomatik başlar.)
7. İşlem bitince başarılı çalışmaya tıkla. Sayfanın altındaki **Artifacts** bölümünden `Lumi-APK` dosyasını indir.
8. İnen ZIP'i aç. İçindeki `app-debug.apk` dosyasını Android telefona gönderip kur.

Not: İlk derleme birkaç dakika sürebilir. GitHub Actions'ın depoda etkin olması gerekir. Bu yöntem debug APK üretir; telefona kurup denemek içindir.
