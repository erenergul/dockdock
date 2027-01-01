# DockDock 0.9.7 geliştirme notları

[Magic Dock ürün sayfası](https://magicdock.app/tr/) kişiselleştirilebilir bir panel, çalışma alanları, temalar ve widget’lar tanıtıyor. Bu özellik kategorilerini DockDock için başlangıç noktası olarak kullandık.

## İnceleme sınırı

[Resmî 1.5.1 build 62 dağıtımının](https://github.com/getnotchnook/magicdock-releases/releases/tag/production-build62) disk görüntüsü salt okunur bağlandı. Uygulama başlatılmadı. [REA](https://rea.tools/tr/get-started/) 7.2.0 ile Mach-O üst bilgisi incelendi. Apple araçlarıyla paket özellikleri ve kütüphane bağımlılıkları kontrol edildi.

| Gözlem | Kanıt |
| --- | --- |
| Intel x86_64 ve Apple Silicon arm64 dilimleri | REA inspect-macho ve lipo |
| Minimum macOS 14.5, LSUIElement etkin | Info.plist |
| AppKit, SwiftUI ve Carbon bağlantıları | otool -L |
| EventKit, CoreAudio, CoreLocation ve ScreenCaptureKit bağlantıları | otool -L |

Bağlı kütüphaneler tek başına bir özelliğin nasıl uygulandığını veya hangi izinlerin istendiğini kanıtlamaz. Fonksiyon düzeyinde dekompilasyon, lisans denetimi incelemesi veya çalışma zamanı takibi yapılmadı. Referans uygulamanın kodu, paket dosyaları, simgeleri ve temaları projeye dahil edilmedi.

## DockDock’un kendi uygulaması

- SwiftUI ayar ekranını, temaları, paneli ve widget’ları çizer. Manzara SwiftUI Canvas ile üretilir.
- AppKit düzeyinde NSPanel, NSStatusItem ve NSWorkspace kullanılır. ⌃⌥W kısayolu Carbon üzerinden kaydedilir.
- Yerel JSON dosyasında çalışma alanları, sabitlenmiş öğeler ve görünüm ayarları tutulur. Ayar dosyası okunamazsa önce yedek alınır.
- REA geliştirme sırasında ayrı kullanıldı. Uygulama ve derleme betiği REA’ya bağlı değildir.

## 0.2.0 karşılaştırması

| Kaynak | Gözlem | DockDock uygulaması |
| --- | --- | --- |
| [Ürün demosu](https://magicdock.app/tr/) | Simge sırası, geniş bilgi kartları, tema değişimi, saat ve takvim panelleri | NSPanel, SwiftUI kartları, popover ve sekiz tema |
| Resmî paketteki Türkçe yerelleştirme dosyası, plutil | Sürükleme, boyut ayırıcıları, macOS Dock içe aktarma ve uygulama grupları ile ilgili seçenekler | Öğeler için ortak sıra, salt okunur Dock içe aktarma, ayrı çalışan uygulama grubu |
| Assets.car, REA inspect_asset_catalog | Tek katalogda 61 kayıt. Kapsam katalog girdileriyle sınırlı. | Var olan görseller taşınmadı. SwiftUI Canvas ve özgün küçük simge çizimleri kullanıldı. |

REA katalog incelemesinin kanıt kimliği `ev_b6ffc8b1c61b378014af797268f9dd5bdfbedc92d3d1eba519c33700430dbfa4`. Yerelleştirme metinleri bir özelliğin nasıl sunulduğunu gösterir. Çalışma zamanındaki davranışın kanıtı sayılmaz. REA’nın plist okuyucusu bu strings dosyasının kodlamasını reddettiği için metin gözlemi Apple plutil ile yapıldı.

0.2.0 sürümünde 13 widget bulunur. Magic Dock’un tüm widget’ları ve temaları, şarkı sözü eşzamanlama, pencere küçük resimleri, birden çok ekranda eşzamanlı paneller ve sistem Dock’unun otomatik olarak devre dışı bırakılması kapsam dışındadır. Music ve Spotify denetimi için kullanıcı tarafından seçilen oynatıcıya otomasyon komutları gönderilir. Takvime yazma işlemi yapılmaz.

## 0.3.0 uygulaması

- Görünürlük ayarı önceki otomatik gizleme tercihlerini korur. Çakışma modu, pencere yöneticisi tarafından bildirilen sınırları ana ekran yüksekliğine göre AppKit koordinatlarına dönüştürür. Gizlenme kararı için pencere görüntüsü gerekmez.
- Küçük resimler isteğe bağlıdır. [SCScreenshotManager](https://developer.apple.com/documentation/screencapturekit/scscreenshotmanager) ile her uygun pencereden tek bir görüntü alınır. Belirli bir pencereyi öne getirme işlemi başlık ve çerçeve eşleştirmesine dayanır. Birden fazla olası eşleşme varsa pencere seçilmez.
- SwiftUI Canvas sahneleri ana panele bağlı bir NSPanel içinde çizilir. Süsleme penceresi fare tıklamalarına yanıt vermez. Hareketli çizimler saniyede en fazla 20 kare hedefler. Paketlenmiş sürümde örnek görsel üretme kodu bulunmaz.
- Test görsellerini üretmek için proje kökünde `OUTPUT=.local/Debug/DockDock.app MODE=debug Scripts/build.sh` ve ardından `.local/Debug/DockDock.app/Contents/MacOS/DockDock --preview` çalıştır. Komut örnek verilerle açılır, kendi pencerelerinden görseller üretir ve kapanır. GIF demoda trenin bir tam turunu göstermek için zaman hızlandırılmıştır.

## 0.4.0 video karşılaştırması

[Kolay Bilgi incelemesindeki](https://www.youtube.com/watch?v=Ed6Y4o4Wfko) bölümler oynatıcıda zaman atlamaları ve Türkçe altyazılarla incelendi. Karşılaştırma, kullanıcıya sunulan seçeneklerle sınırlı. Hareket süreleri ve çizimler DockDock için tasarlandı.

| Bölüm | DockDock karşılığı |
| --- | --- |
| [Sistem kartları](https://www.youtube.com/watch?v=Ed6Y4o4Wfko&t=122s) | CPU, ağ ve sistem halkaları. 1, 2, 5 veya 10 saniye aralıkla ölçüm |
| [Evcil hayvanlar](https://www.youtube.com/watch?v=Ed6Y4o4Wfko&t=149s) | İki özgün piksel karakter ve besleme veya oyun tepkileri |
| [Pencere seçimi](https://www.youtube.com/watch?v=Ed6Y4o4Wfko&t=184s) | Görünür pencereler ve isteğe bağlı küçük resimler |
| [Panel hareketleri](https://www.youtube.com/watch?v=Ed6Y4o4Wfko&t=207s) | Bitişik, Sıvı ve Yüzen kart. SwiftUI görünüm koordinatları AppKit ekran koordinatlarına çevrilir. Açılış yönü DockDock’un konumuna göre belirlenir. |
| [Pano](https://www.youtube.com/watch?v=Ed6Y4o4Wfko&t=232s) | İsteğe bağlı bellek içi geçmiş, arama ve tür filtresi |
| [Simge ve göstergeler](https://www.youtube.com/watch?v=Ed6Y4o4Wfko&t=297s) | Çalışma alanına özel paket, yerel PNG veya ICNS ve çalışan uygulama işaretleri |

Özel widget oluşturucu, macOS pencerelerine özel küçültme efektleri, ses ve parlaklık göstergeleri, çoklu ekranda eşzamanlı paneller ve kalıcı evcil hayvan bakım sistemi bu sürümde yok. DockDock sistem Dock’unun ayarlarını değiştirmez.


## 0.4.1 Sıvı stili

[İncelemedeki Sıvı seçimi](https://www.youtube.com/watch?v=Ed6Y4o4Wfko&t=204s) hareketin görsel hedefini gösterir. Orijinal hızlar ölçülmedi. DockDock her karede tıklanan öğeye göre bir Bézier eğrisi çizer. Panelin tepe ve taban genişliği ayrı zamanlarda değişir. Aynı eğrinin taban aralığı, Dock kenar çizgisini yalnızca temas ettiği yerde keser. Başlık ve düğmelerin en boy oranı değişmez. Testler üç kenarı, ekran sınırlarına yakın başlangıç noktalarını, ilk yükselişi ve hareketin durmasını kapsar.


## 0.5.0 karşılaştırması

[Video](https://www.youtube.com/watch?v=Ed6Y4o4Wfko) için Türkçe konuşma dökümü ve seçili kareler incelendi. Aşağıdaki farklar videoda gösterilen sürüme göredir.

| Bölüm | DockDock 0.5.0 | Kalan fark |
| --- | --- | --- |
| [Çalışma alanları, 01:17](https://www.youtube.com/watch?v=Ed6Y4o4Wfko&t=77s) | Sonraki alan için ⌃⌥W, alan başına isteğe bağlı ⌃⌥1–9 ataması | Serbest tuş kaydı ve yüklü uygulama kataloğu yok. |
| [Widget galerisi, 01:34](https://www.youtube.com/watch?v=Ed6Y4o4Wfko&t=94s) | Doluluk çubuğu, tahmini simge sayısı, arama ve 19 widget | Videoda 80 hazır seçenek var. Saat, takvim ve hava durumu çeşitlerinin tümü bulunmuyor. |
| [Widget oluşturma, 02:03](https://www.youtube.com/watch?v=Ed6Y4o4Wfko&t=123s) | Yerleşik kartlar eklenebilir ve sıralanabilir. | Özel widget oluşturucu ve özel uygulama grupları yok. |
| [Evcil hayvanlar, 02:24](https://www.youtube.com/watch?v=Ed6Y4o4Wfko&t=144s) | Kedi ve köpek, besleme ve oyun | Kalıcı bakım sistemi yok. |
| [Pencereler, 03:02](https://www.youtube.com/watch?v=Ed6Y4o4Wfko&t=182s) | ⌥Tab veya ⌃⌥Tab ile liste, ok tuşları ve Return, isteğe bağlı anlık resimler | Altı görünüm ve sürekli canlı görüntü yok. |
| [Animasyonlar, 03:22](https://www.youtube.com/watch?v=Ed6Y4o4Wfko&t=202s) | Üç kart açılışı. Sıvı kart, tıklanan simgeye dar bir eğriyle bağlanır. | Uygulama pencerelerine özel küçültme efekti yok. Sıvı hareketi gözle yorumlandı. |
| [Pano, 03:46](https://www.youtube.com/watch?v=Ed6Y4o4Wfko&t=226s) | ⌃⌥V, arama ve filtreleme | Geçmiş en fazla 20 öğe ve yalnızca bellekte tutulur. |
| [Canlı etkinlik, 04:30](https://www.youtube.com/watch?v=Ed6Y4o4Wfko&t=270s) | Sistem ölçümleri kartlarda görünür. | Ses ve parlaklık göstergeleri yok. |
| [Görünüm ve ekranlar, 04:46](https://www.youtube.com/watch?v=Ed6Y4o4Wfko&t=286s) | Yerel simge değişimi, gösterge stilleri ve tek ekran seçimi | Gösterge rengi temaya bağlı. Eşzamanlı ekran başına düzen yok. |

Kod araçları, macOS NSWorkspace uygulama listesini kullanır. Önde, arka planda ve gizli durumu yalnızca uygulamaya aittir. Bir kodlama görevinin tamamlandığını veya işlem yaptığını bildirmez.

### Tekrarlanabilir kontrol

`swift test` sonrasında `OUTPUT=.local/Debug/DockDock.app MODE=debug Scripts/build.sh` ile test uygulamasını derle. Başka bir DockDock kopyası açıksa kısayollar çakışabilir. `.local/Debug/DockDock.app/Contents/MacOS/DockDock --preview --widgets` ile uygulama içi testleri çalıştır. Test, dokuz geçici çalışma alanında Carbon kısayollarını kaydeder, doğrudan uygulama olaylarını sınar ve 19 kartı açar. Takvim ve Odak üç kenarda kontrol edilir. Pano izleme, gerçek etkinlikler, pencere listesi ve İndirilenler testi bu modda devre dışıdır. Görseller yerel .local klasörüne yazılır. Fiziksel klavye ve izin isteyen hizmetler ayrıca sınanmalıdır.


## 0.6.0 güncellemesi

[Widget oluşturma](https://www.youtube.com/watch?v=Ed6Y4o4Wfko&t=123s) ve [pencere değiştirici](https://www.youtube.com/watch?v=Ed6Y4o4Wfko&t=182s) bölümlerinden yola çıkılarak iki özellik geliştirildi. Yukarıdaki 0.5.0 tablosu önceki sürümü belgeler.

- Dört özel kart türü ve 19 yerleşik widget bulunur. Aynı türden iki kartın kimlikleri farklıdır. Özel kart tanımı, paneldeki sırasından ve sabitlenme durumundan bağımsız olarak saklanır. Dosyalar ve uygulamalar yerinde kalır.
- Pencere değiştirici altı görünüm sunar. Küçük resimler isteğe bağlı anlık görüntülerdir. Sürekli ekran yayını yapılmaz. Kısayol ikinci basışta sıradaki pencereyi seçer. Return ile onaylanır.
- Kartın içeriği değiştiğinde ideal boyut yeniden ölçülür. Özellikle pencere listesi, pano ve farklı yüksekliğe sahip saat sekmelerinde çerçeve güncellenir.
- Test derlemesinde `.local/Debug/DockDock.app/Contents/MacOS/DockDock --preview --studio` dört örnek kartı ve altı pencere görünümünü sınar. Liste ve küçük resimler uygulama içinde üretilir. Bu kontrol gerçek pencerelerin görüntülerini kaydetmez.

Önceki tablodaki hazır widget sayısı, serbest tuş kaydı, kalıcı evcil hayvan bakımı, özel küçültme efektleri, ses ve parlaklık göstergeleri ve eşzamanlı çoklu ekran düzenleriyle ilgili farklar sürüyor.

## 0.7.0 güncellemesi

Dock simgesinde ve pencere değiştiricide bağımsız canlı önizleme seçenekleri bulunur. Sabit modda SCScreenshotManager, canlı modda tek pencereyle sınırlı SCStream kullanılır. [Apple’ın ScreenCaptureKit örneği](https://developer.apple.com/documentation/screencapturekit/capturing-screen-content-in-macos) akış yapılandırmasını ve karelerin alınmasını anlatır.

- Görünür kartlar arasından en fazla dördü canlı yayın alır. Odaklı düzende yalnızca seçilen pencere yayın alır. Ses girişi kapalıdır. Çıkış 480 × 300 piksel ve 15 kare/sn ile sınırlıdır.
- Tam kareler arka planda işlenir. Arayüz yetişemediğinde yalnızca en güncel kare bekler. Panelin görünüm görevi iptal edildiğinde çıkış kaldırılır ve akış durdurulur.
- Normal testler için `swift test` kullanılır. macOS 14.4 ve üzerindeki etkileşimli bir oturumda `DOCKDOCK_TEST_CAPTURE=1 swift test` komutu testin kendi renk değiştiren penceresini kullanarak akışı, görünür alanı ve kapanışı da kontrol eder.
- Ekran izni bulunan test derlemesinde `.local/Debug/DockDock.app/Contents/MacOS/DockDock --preview --live-test` komutu DockDock’un örnek ayar penceresini iki farklı sekmede gösteren kartı .local klasörüne kaydeder. Bu deneme başka uygulamaların pencerelerini kullanmaz.

## 0.7.1 güncellemesi

Canlı modda imleç bir uygulama simgesinde 180 ms beklediğinde DockDock uygulama adını gösterir ve pencere listesini ister. Görünecek kartların yayınları aynı anda başlar. İlk kareler için en fazla 180 ms beklenir. Kart açıldığında aynı yayın devam eder. İmleç hazırlık sırasında simgeden ayrılırsa görev iptal edilir. Pencere değiştiricideki 90 ms bekleme de kaldırıldı. Sabit modun zamanlaması korunur.

## 0.7.2 güncellemesi

- Sıkı ve Simgeler düzenlerinde açık önizleme ayarı artık seçili pencereye uygulanır. Düzen değiştiğinde önceki kart, yeni kartın devraldığı yayını kapatamaz.
- Dock, ekran kaydı izni eksik olduğunda veya eşleşen uygulamanın görünür penceresi olmadığında simgenin üzerinde bilgi gösterir. Erişilebilirlik izni, görüntüyü izlemek için gerekli değildir.
- Test derlemesinde `--preview --live-test` simge üzerinde beklerken kullanılan kodu çalıştırır. Ardından altı pencere düzeni arasında geçerek her birinde örnek pencere yayınının etkin olduğunu denetler. Kontrol için yalnızca uygulamanın kendi örnek penceresi kullanılır.
- `--preview-status` ekran iznini kontrol edip uygulama arayüzünü açmadan çıkar. İzin istemez veya değiştirmez.

## 0.7.3 güncellemesi

Yerel imza ayarlandıktan sonra her derleme aynı Apple Development sertifikasını kullanır. İmzalı bir güncelleme kurulmadan önce `Scripts/verify-update.sh` eski ve yeni paketin birbirlerinin kod kimliği koşullarını sağlayıp sağlamadığını sınar. Bu doğrulama macOS izinlerini vermez veya taşımaz. [Apple’ın kod imzalama belgesi](https://developer.apple.com/library/archive/technotes/tn2206/_index.html) macOS’un kod kimliğini nasıl tanıdığını açıklar.

## 0.8.0 güncellemesi

Codex ve Antigravity kartları uygulamaları macOS paket kimlikleriyle tanır. NSWorkspace bildirimleri açılış, çıkış, gizlenme ve öne gelme durumlarını günceller. Kapalı uygulamanın kartı sıralamada korunur ve panel ölçümüne katılmaz. Tercihler çalışma alanına göre kaydedilir. Önizleme izni uygulama durumunu görmek için gerekli değildir.

Test derlemesinde `--preview --assistants` komutu çalışan Codex veya Antigravity kartlarını iki panel yönünde ve ayrı ayrıntı pencerelerinde sınar. Test sırasında bu uygulamaların pencereleri kaydedilmez.

## 0.9.0 güncellemesi

- Açık kartlar dört saniyede bir yerel görev durumlarını okur. Codex için son 64 arşivlenmemiş ana oturumdan son bir saatte güncellenenler kontrol edilir. Son turu inProgress olanlar gösterilir. Uzun süre güncellenmeyen bir görev listeden düşebilir. Kapanış olayı yazılmamışsa eski bir görev geçici olarak görünebilir.
- Codex kota ölçümü 30 saniyede bir en son dört oturum dosyasının son 512 KiB bölümünde aranır. Yalnızca token_count içindeki rate_limits verisi kullanılır. Bu değer hesap değişikliklerinden sonra yeni veri gelene kadar önceki hesaba ait olabilir.
- Antigravity için conversation_summaries.db içindeki ana görev durumları okunur. Google imzalı `agy usage --json` komutu beş dakikada bir, kota süresi dolunca veya elle yenilemede çalışır. Görev adları bu komuta gönderilmez. Google CLI kaynak arşivinde yer almaz.
- Yerel veritabanları salt okunur açılır. Bu biçimler uygulama güncellemeleriyle değişebilir. Eksik veri sıfır olarak gösterilmez.
- Hata ayıklama derlemesinde `--preview --assistants` yalnızca görev ve kota sayılarını raporlar. `--preview --assistant-design` görsel denemelerde örnek görev ve kota değerleri kullanır.

Yerel test paketini `MODE=debug Scripts/build.sh` ile oluştur. Varsayılan konum `.local/Debug/DockDock.app`, uygulama adı DockDock Debug ve kimlik `org.dockdock.launcher.debug` olur. Ana sürüm `dist/DockDock.app` konumunda ve `org.dockdock.launcher` kimliğindedir. Test paketi ana uygulamanın izinlerini kullanmaz.

## 0.9.1 · Widget ve simge önizlemeleri

- SwiftUI kartları ve uygulama önizlemeleri aynı yerleşimi, hareketi ve yüzeyi kullanır. Alt, sol ve sağ kenarda Sıvı kartın tabanı simgenin konumundan genişler. Dock’un kenar çizgisi, kartın temas ettiği aralıkta gizlenir.
- Sabit ve Canlı önizlemelerde simge üzerinde 180 ms beklendikten sonra pencere listesi istenir. Ayrı ad balonu kaldırıldı. Canlı modda ilk kareler için en fazla 180 ms ek bekleme korunur. Önizlemeler kapalıysa simge adı görünür.
- `MODE=debug Scripts/build.sh` ardından `.local/Debug/DockDock.app/Contents/MacOS/DockDock --preview --liquid` ile takvimi ve örnek pencereyi Lagün temasında sınayabilirsin. Bu kontrol yalnız DockDock’un kendi görünümlerini kullanır. Çıktılar `.local/open-liquid.gif` ve `.local/peek-liquid.png` dosyalarına yazılır.

## 0.9.2 · Dosya Rafı ve Odak

- Çalışma alanının isteğe bağlı `shelf` alanında yalnızca yerel dosya ve klasör yolları tutulur. Eski ayarlara otomatik widget eklenmez. Raf listesi değişirken açık kart ekranda kalır.
- `FocusTimer` bitiş zamanını veya duraklatılmış süreyi kullanıcı tercihlerinde saklar. Eski ve bozuk kayıtlar varsayılan süreye döner. 0.9.1, oturumu diske yazmadığı için ilk geçişten önceki sayaç kurtarılamaz.
- `DOCKDOCK_TEST_CAPTURE=1 swift test` komutu, ekran izni olan test ortamında kendi test pencerelerinin yayın kontrollerini de çalıştırır. `MODE=debug Scripts/build.sh` ile test paketi oluşturulur. Test paketini `--preview --shelf` ile çalıştırmak örnek dosyalarla rafı, `--preview --widgets` ile çalıştırmak tüm yerleşik kartları sınar. Kısayol kontrolünde uygulama içi Carbon olayları kullanılır.
- [Sürüm planı ve açık kontroller](yol-haritasi.md)

## 0.9.3 · Birleştirilmiş geliştirme sürümü

Bu bölüm önceki sürümlerdeki özellik farklarını günceller. Yeni sürümde 26 yerleşik widget, 14 tema, sekiz hareketli sahne ve üç arayüz dili bulunuyor. Çoklu ekran, özel tuşlar, pencere komutları, kalıcı evcil hayvan gelişimi, seçilen dosyadan zamanlı metin, desteklenen oynatıcıların ses ayarları ve isteğe bağlı Claude Code profili eklendi.

### Doğrulama

- 26 kart, üç kenardaki Takvim ve Odak yerleşimleri, uygulama içi Carbon kısayol olayları, yeniden atama ve dört yeni sahnenin görünürlüğü test edildi.
- Apple Silicon üzerinde DockDock’un kendi dört renkli test penceresiyle kısa bir ölçüm yapıldı. İlk dört yayın yaklaşık 0,19 saniyede hazırdı. Dört saniyelik iki örnekte test sürecinin işlemci kullanımı yayın kapalıyken yaklaşık %1,3, canlıyken %9,8 oldu. Süreçte o ana kadarki en yüksek bellek kullanımı 109 MiB ve 125 MiB idi. Pencereler yayın kapalıyken de güncellendi. Bu sayılar XCTest sürecine aittir. Gerçek kullanımda pencere boyutu, içerik ve cihaz sonuçları değiştirir.
- Tekrar ölçmek için önceden ekran izni bulunan bir test oturumunda `DOCKDOCK_TEST_CAPTURE=1 DOCKDOCK_TEST_LOAD=1 swift test --filter testFourStreamsReleaseFrames` çalıştır. Ses çıkışını değiştirmeden sınamak için `DOCKDOCK_TEST_AUDIO_READ=1` kullan. Eski ayar dosyasını salt okunur sınamak için `DOCKDOCK_TEST_UPGRADE` ortam değişkenine dosyanın yolunu ver.
- Örnek aygıtlarla oluşturulan [ses kartı](audio-sample.png) ve sahne görselleri yerel test ekranından alındı. Gerçek aygıt adı, hatırlatıcı veya görev içeriği kullanılmadı.

## 0.9.4 · Çentik kontrolleri

- `MODE=debug Scripts/build.sh` ardından `.local/Debug/DockDock.app/Contents/MacOS/DockDock --preview --island` ile test et. Deneme penceresi yalnızca kendi görünümünü kaydeder. Örnek görev, kota ve dosya yolları kullanır. Ekran görüntüleri `.local` altına yazılır.
- 1800 × 1169 puntoluk ekranda macOS 220 × 38 puntoluk kamera alanı bildirdi. Kapalı panel 360 × 41, açık panel 482 × 282 punto ölçüldü. Her iki durumda üst kenar ekranın üst sınırında kaldı. Diğer çözünürlüklerde yerleşim ekran bilgilerinden hesaplanır.
- Test paneline gönderilen fare olaylarıyla görevler açıldı, ayrıntı satırı ve Odak sekmesi seçildi, çalışan sayaç duraklatıldı. Raf işleyicisi iki örnek dosya yolu aldı. Kısa bildirimden sonra panel eski boyutuna döndü. Kapatma ve devre dışı bırakma da sınandı.
- `IslandTests` kamera alanı, farklı ekran başlangıç koordinatları, çentiksiz menü yerleşimi, yinelenen bildirimler, eski ayarlar ve çalışma alanına göre raf ayrımını kapsar. Çentiksiz ekran fiziksel olarak denenmedi.

## 0.9.5 · NotchDock karşılaştırması

[Ürün sayfası](https://notchdock.app/) ve [geliştiricinin kullanım rehberi](https://github.com/rohanrony/notchdock) işlevleri ve etkileşimleri tanımlamak için kullanıldı. [Resmî sürümdeki](https://github.com/rohanrony/notchdock/releases) NotchDock 0.22.0 (61) disk görüntüsü salt okunur incelendi. Katı imza denetimi, paket içindeki Sparkle.framework için ek dosya bilgileri hatası verdi. Uygulama kurulmadı ve çalıştırılmadı. Çalışma anındaki davranış ve zamanlama birebir doğrulanmadı.

### REA kayıtları

| Gözlem | Kaynak ve kanıt kimliği |
| --- | --- |
| DMG dosya envanteri | `ev_22c9f4aaf15ebe89f6a2a3eb238454328781d1d2010593d7fdab1b89c833f83f` |
| Paket sürümü ve izin açıklamaları | `Info.plist` · `ev_477009d580c44574af43c209e87d2cbff0b488bb4c55a64f67949ef2844a918d` |
| arm64 Mach-O yapısı | `ev_80d64de349e22619899c29a0f79f9447ea1c229077be479e9df45b0323faa706` |
| Yenileme, görünüm ve süre parametreleri | `AppConfig.json` · `ev_a6c004a86c4f20c06a6934c954e7ade6a4bb7f44c19a7be001cc83955de47390` |
| Pomodoro evreleri, sabitleme ve dönüşümlü göstergelerle ilgili alanlar | `__swift5_reflstr` · `ev_59f5cc92e2def3abb02704b85c0508bf8d33236e7cf499ba88e0c0506243b8b6` |
| Metinler, notlar, spor ve piyasa ayarlarına ilişkin dizgiler | `__cstring` · `ev_bac1876fb2a1c88b8fa349f2e46c3fb25293116554904e757c4d30082e031900` |

Derin Swift tür analizi için gereken sağlayıcı kurulu değildi. Statik bulgular özelliklerin varlığına işaret eder. DockDock’un Swift kaynakları, denetimleri, yerel depolama ve veri bağlantıları bağımsız geliştirildi. Üçüncü taraf uygulama, görselleri ve inceleme kayıtları kaynak paketine eklenmedi.

### Uygulanan kapsam

Çentik 10 sekme içerir. Kapalı panelde etkinlikler 15 saniyelik aralıklarla yer değiştirir. Sabitleme, menüye küçültme, toplantı bağlantıları, liste ve metin yönetimi, çalışma ve mola aşamaları, süre seçimi, maç ve fiyat göstergeleri eklendi. Apple Notlar eşitlemesi, Kaset, SSH oturumu yönetimi, ajan taleplerini onaylama ve yeni yapay zekâ API’si kapsam dışındadır.

Uygulamanın kendi test panelinde 10 sekme, iğne, küçültme ve geri getirme, sayaç duraklatma, bildirim kapanışı ve dosya rafı sınandı. ESPN ve Yahoo Finance için herkese açık örnek yanıtlar yerel testte çözümlendi. Canlı maç bildirimi ve gerçek hesaplarda takvim veya oynatıcı işlemleri denenmedi.

## 0.9.6 · Çentik geçişleri

Görünen alanın eni ve boyu birlikte değişir. İçerik açık panel ölçüsünde kalır. Geçişin üst kenarı, orta noktası ve kamerayı kapsaması 21 konumda denetlendi. İki yandaki imleç hedefleri ekranın farklı bir başlangıç noktasıyla sınandı. Menü modu için yuvarlatılmış köşeler kontrol edildi.

Debug panelinde on simgenin konumuna gerçek AppKit fare olayları gönderildi. Sabitleme, odak sayacını duraklatma, orta ve sağ hedefler, kapanırken bildirim ve yeniden açma, Esc, küçültme ve geri yükleme geçti. 115 test hatasız tamamlandı. Bunlar farklı ekranlarda kare hızı ölçümü veya fiziksel imleçle kullanım testi değildir.

Yerel Apple Development imzası iki yönde karşılaştırıldı. 0.9.5 → 0.9.6 geçişinde yerel ayar dosyası değişmedi. Güncellenen uygulama ekran kaydı iznini doğruladı.

## 0.9.7 · Canlı çentik

Yalnız görev, yalnız parça ve iki kaynağın birlikte etkin olduğu durumlar uygulamanın örnek verileriyle denendi. [Tek görev satırı](island-live-task.png) ile [tek müzik satırı](island-live-music.png) kameranın altında aynı konumu kullanır. İkisi birlikte etkinse panel ikinci satıra genişler.

Uygulama içindeki test, kamera hizasına, alt tutamaca ve iki farklı satıra AppKit olayları gönderdi. 119 yerel test geçti. Gerçek bir Mac üzerinde aktif görevle tek satıra otomatik açılma doğrulandı. Oynatıcı kontrolleri için gerçek bir müzik hesabı kullanılmadı.
