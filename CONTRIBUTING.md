# DockDock’a katkı

Geliştirme için macOS 14 veya üzeri ve güncel bir Xcode kullan. Harici paket bağımlılığı yok.

1. Bir dal aç ve `swift test` ile mevcut davranışı kontrol et.
2. `MODE=debug Scripts/build.sh` ile ayrı kimlikli test uygulamasını oluştur. `.local/Debug/DockDock.app` yerel sürümün üzerine yazmaz.
3. Değişikliğin için tekrarlanabilir bir test ekle. Yeni bir ayar için eski JSON dosyalarında alanın eksik olabileceğini hesaba kat. Arayüz metinlerini Türkçe, İngilizce ve İspanyolca yaz.
4. Görsel değişikliklerde `.local/Debug/DockDock.app/Contents/MacOS/DockDock --preview --widgets` ile örnek panelleri aç. Sonuçları `.local` altında incele. Hareketi Azalt, klavye, farklı ekran kenarları ve izin reddini de dene.
5. `Scripts/source.sh` ile kaynak arşivini oluştur. Değişikliğin amacını, testleri ve denemediğin durumları katkı açıklamasına ekle.

Ekran yakalama testleri normal çalışmada atlanır. Daha önce izin verilmiş bir test ortamında `DOCKDOCK_TEST_CAPTURE=1 swift test` çalıştırabilirsin. Testler yalnızca test sürecinin örnek pencerelerini kullanır.

Hata bildirimlerinde kişisel yolları, görevleri, bildirimleri ve kullanıcı adlarını gizle. Gerçek ayarlar, ekran görüntüleri, oturum verileri, uygulama paketleri, imza bilgileri ve sertifikalar depoya girmemeli. Katkılarda [GPL-3.0-only](LICENSE) lisansına uygun kendi kodunu ve paylaşma hakkına sahip olduğun materyalleri kullan.
