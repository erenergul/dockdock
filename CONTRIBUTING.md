# DockDock’a katkı

Geliştirme için macOS 14 veya üzeri ve güncel bir Xcode kullan. Harici paket bağımlılığı yok.

1. Bir dal aç ve `swift test` ile mevcut davranışı kontrol et.
2. `MODE=debug Scripts/build.sh` ile ayrı kimlikli test uygulamasını oluştur. `.local/Debug/DockDock.app` yerel sürümün üzerine yazmaz.
3. Değişikliğin için tekrarlanabilir bir test ekle. Yeni bir ayar için eski JSON dosyalarında alanın eksik olabileceğini hesaba kat. Arayüz metinlerini Türkçe, İngilizce ve İspanyolca yaz.
4. Görsel değişikliklerde `.local/Debug/DockDock.app/Contents/MacOS/DockDock --preview --widgets` ile örnek panelleri aç. Sonuçları `.local` altında incele. Hareketi Azalt, klavye, farklı ekran kenarları ve izin reddini de dene.
5. `Scripts/source.sh` ile kaynak arşivini oluştur. Değişikliğin amacını, testleri ve denemediğin durumları katkı açıklamasına ekle.

Ekran yakalama testleri normal çalışmada atlanır. Daha önce izin verilmiş bir test ortamında `DOCKDOCK_TEST_CAPTURE=1 swift test` çalıştırabilirsin. Testler yalnızca test sürecinin örnek pencerelerini kullanır.

Hata bildirimlerinde kişisel yolları, görevleri, bildirimleri ve kullanıcı adlarını gizle. Gerçek ayarlar, ekran görüntüleri, oturum verileri, uygulama paketleri, imza bilgileri ve sertifikalar depoya girmemeli. Katkılarda [GPL-3.0-only](LICENSE) lisansına uygun kendi kodunu ve paylaşma hakkına sahip olduğun materyalleri kullan.

## Galeriye tema ekleme

Tema atölyesinde tasarımını dışa aktar. `Resources/Themes.json` dizisine benzersiz bir `name`, görünen adın için `author` ve dışa aktardığın JSON nesnesi için `style` alanını ekle. Görünüm önizlemesiyle bir pull request aç. Galeride betik, HTML veya harici görsel kullanılmaz. Doğrulamak için `swift test --filter NextTests/testCheckedThemes` çalıştır.

## Yerel paket ve testler

`UNIVERSAL=1 Scripts/build.sh` ardından `Scripts/dmg.sh` çalıştır. İkinci betiğe farklı bir uygulama yolu da verebilirsin. Paket `dist/` dizinine çıkar. Yerel paketi genel yayın olarak dağıtma.

`MODE=debug Scripts/build.sh` ile hazırlanan uygulamada `--preview --onboarding-demo`, `--preview --widgets` ve `--preview --island --doki-demo` örnek verilerle çalışır. `--doki-self-test` Yelda sesiyle üretilen kısa örnekleri çevrimdışı tanır. Mikrofonu açmaz, izin istemez ve komut çalıştırmaz. Türkçe ses verisi ve önceden verilmiş konuşma tanıma izni gerekir.

## İsteğe bağlı güncelleme desteği

Normal derleme harici paket gerektirmez. İmzalı dağıtım için `Scripts/sparkle.sh` sabitlenmiş Sparkle SDK’sını indirir ve SHA-256 özetini doğrular. `SPARKLE=1` ve `SPARKLE_PUBLIC_KEY` ile derlenen paketler Sparkle’ı kullanır. `DEVELOPER_ID` yalnızca dağıtım için seçilen yerel kimliğin parmak izidir. Özel anahtarları, hesap ayarlarını ve kimlik bilgilerini depoya koyma.

Apple onayından sonra dağıtım arşivini Sparkle ile imzalayıp `appcast.xml` dosyasını GitHub sürümüne ekle. Yeni paketlerin derleme numarası önceki yayımlanmış paketten yüksek olmalıdır. Çatallarda `SUFeedURL` ve GitHub adreslerini kendi yayınına yönlendir.
