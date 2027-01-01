# DockDock

**macOS 14+** · SwiftUI + AppKit · [English](#english) · [GPL-3.0-only](LICENSE) · [Katkı rehberi](CONTRIBUTING.md)

macOS için Swift ile yazılmış, açık kaynaklı, kişiselleştirilebilir bir uygulama paneli.
Uygulamalar, dosyalar, klasörler, web bağlantıları ve widget’lar çalışma alanına göre değişir.

## 0.9.7 · Canlı çentik

![Kamera altında çalışan görev ve çalan parça, örnek veriler](docs/island-live.png)

Çentik, etkin görev veya müzik başladığında kendiliğinden büyür. İkisi de etkinse iki satırı birlikte gösterir. Görev satırı Görevler’i, parça satırı Müzik’i açar. Ekran görüntülerindeki adlar ve kullanım bilgileri örnektir.

- **Görevler** · Etkin çalışma alanında ilgili ajan kartını aç. Codex, Antigravity ve isteğe bağlı Claude Code bağlantısının sunduğu başlıklar gösterilir. Birden fazla görev varsa sıra 15 saniyede bir değişir. Ekran paylaşmadan önce **Ayarlar → DockDock Island → Çentikte görev adlarını gizle** seçeneğini kullan.
- **Müzik** · Müzik sekmesinden Music veya Spotify’ı bir kez seç. macOS isterse Otomasyon iznini onayla. Oynatıcı seçimi yeniden başlatmada hatırlanır. Parça duraklatıldığında satır kapanır. Bağlantıyı keserek seçimi kaldırabilirsin.
- **Kamera** · İmleç fiziksel kamera alanında görünmeyebilir. Çentik boşken kameranın hemen altındaki çizgiye tıkla. Görev veya müzik varsa görünen satırı seç. Menü çubuğundan **Çentiği aç** komutu da kullanılabilir.
- **Görünüm** · Canlı satırları **Ayarlar → DockDock Island** bölümünde kapatabilirsin. Liquid Glass için macOS 26 ve uyumlu SDK gerekir. Daha eski sürümlerde sistemin yarı saydam yüzeyi kullanılır.

## Hızlı kurulum

Xcode yüklü bir Mac’te kaynak kodunu derlemek için Terminal’de çalıştır.

```sh
git clone https://github.com/erenergul/dockdock.git
cd dockdock
Scripts/build.sh
open dist/DockDock.app
```

[Kaynak ZIP](https://github.com/erenergul/dockdock/archive/refs/heads/main.zip) · [Derleme ve yerel imzalama](#derleme) · [Hata bildir](https://github.com/erenergul/dockdock/issues/new/choose)

![Piksel temasının hızlandırılmış görünümü](docs/dockdock-pixel.gif)

## 0.9.6 · DockDock Island

Çentik açılırken üst kenar kameraya sabit kalır. Panelin dış çizgisi büyürken içerik son genişliğinde çizilir. **Hareketi Azalt** açıksa geçiş anında tamamlanır. On sekmenin konumu seçim sırasında sabit kalır. Etkin sekmenin adı sol üstte görünür.

- Ortaya tıklandığında gösterilen etkinlik açılır. Etkinlik yoksa aynı oturumda son kullandığın sekmeye dönersin. Sol ve sağ simgeler kendi araçlarını açar.
- **Ayarlar → DockDock Island → İmleci çentikte bekletince tam paneli aç** seçeneği ortada ve iki yanda çalışır. İmleci çektiğinde panel kapanır. İçeride tıklarsan açık kalır.
- Görev satırları, kaynak uygulamanın sunduğu son görevi ve kalan kotayı gösterir. Aşağıdaki ekran örnekleri deneme verileri kullanır.


## 0.9.5 · Çentikte 10 sekme

Kamera çentiğine tıkla. Açık panelde simgelerin üzerine gelerek sekme adlarını görebilirsin. Sağ üstteki iğne paneli açık tutar. Oklar paneli menü çubuğuna küçültür. Geri dönmek için menü çubuğundaki DockDock simgesinden **Çentiğe geri getir** seçeneğini kullan. **Ayarlar → DockDock Island** altında sekmelerin sırasını ve canlı bilgilerin 15 saniyede bir değişmesini ayarlayabilirsin.

| Takvim ve Anımsatıcılar | Özel süre ve Pomodoro |
| --- | --- |
| ![Çentikte takvim](docs/island-calendar.png) | ![Çentikte zamanlayıcı](docs/island-timer.png) |
| **Yerel yapılacaklar** | **Notlar** |
| ![Örnek liste](docs/island-todo.png) | ![Örnek not](docs/island-notes.png) |

- **Takvim** bir aya göz atmanı, seçilen günü ya da gelecek yedi günü görmeni sağlar. Sonraki bir saat içinde başlayan toplantıların geri sayımı çentikte görünür. Tanınan HTTPS bağlantılarında Katıl düğmesi Google Meet, Zoom, Teams veya Webex adresini açar. Sağdaki Anımsatıcılar listesi açık işleri gösterir ve seçilen günden bağımsızdır.
- **Yapılacaklar** içinde yerel işler oluştur, grupla, sırala ve tamamla. Ayrı Anımsatıcılar görünümünde yapılan değişiklikler macOS’a yazılır.
- **Notlar** ve **Metinler** arama ve tek tıkla kopyalama sunar. Artı düğmesiyle eklenen kayıtlar ve yerel işler `~/Library/Application Support/DockDock/island-items.json` içinde düz metin olarak saklanır. Bu dosya ayar yedeğine girmez. Parola ve gizli anahtar saklamak için kullanma. Hızlı not, Dock’taki ortak notu açar. Apple Notlar eşitlemesi yoktur.
- **Odak** için 1 saniye ile 60 dakika arasında süre belirle. **Pomodoro** ile 1–90 dakikalık çalışma, 1–30 dakikalık mola ve 1–12 tur seç. Mola ve sonraki tur otomatik başlar. Atla düğmesi bir sonraki aşamaya geçer.
- **Müzik** alanında Music ve Spotify süre bilgisi verdiğinde ilerleme çubuğuyla parçada konum seçebilirsin. Görevler ve Raf, ana Dock’la aynı verileri kullanır.

### İsteğe bağlı veri bağlantıları

- **Skorlar** bölümünde ligi seçip **ESPN’e bağlan** düğmesine tıkla. Bir maçı iğneyle seçebilirsin. Takip edilen canlı maçın skoru değiştiğinde kapalı panel kısa bildirim gösterir. ESPN yalnızca seçilen ligi alır. Bağlantıyı Kapat düğmesiyle sonlandırabilirsin.
- **Piyasa** bölümünde sembolü yazıp **İzle** düğmesine bas. Yahoo Finance’e seçili sembol ve dönem gönderilir. En fazla 12 sembol saklanır. Yalnızca seçili sembol yenilenir. Listeden çıkar komutuyla son sembolü kaldırınca istekler durur.

Bu servisler başlangıçta kapalıdır. Seçimlerin Mac’te saklanır. Island etkinken canlı skorlar yaklaşık 30 saniyede, diğer maçlar 10 dakikada ve seçili fiyat 3 dakikada bir yenilenir. Servisler gecikebilir veya istekleri sınırlayabilir. Grafik ve skor görselleri örnek veridir. [İnceleme ve kapsam](docs/inceleme.md) kullanılan yöntemleri ve sınırları açıklar.

## 0.9.4 · DockDock Island

Kamera çentiğinin solunda etkin görev sayısı, sağında odak süresi görünür. Odak çalışmıyorsa sağ taraf çalan müziği veya dosya rafını gösterir. 0.9.7 ile canlı satırda görev adı görünebilir. Gizlilik ayarı başlıkları saklar.

![Örnek görev sayısı ve odak süresi](docs/island-compact.png)

Görev sayısına tıklayarak görevleri, sayaca tıklayarak odak aracını aç. Sekmelerle araç değiştir. Kapatmak için Esc tuşuna bas, panel dışına tıkla veya üstteki kapatma düğmesini kullan. Çentiksiz ekranda **menü çubuğu → DockDock → Çentiği aç** yolunu kullan. Birden çok ekran bağlandığında tek bir Island görünür. Seçili ekranda çentik yoksa çentikli ekran tercih edilir.

| Görevler | Odak |
| --- | --- |
| ![Örnek görevler ve kotalar](docs/island-tasks.png) | ![Odak sayacı](docs/island-focus.png) |
| **Müzik** | **Dosya rafı** |
| ![Oynatıcı bağlantısı](docs/island-music.png) | ![Boş raf](docs/island-empty.png) |

- **Görevler** mevcut Codex, Antigravity ve Claude Code kartlarının verilerini kullanır. Satırı seçerek [görevleri, kalan kotayı ve yenilenme zamanını](docs/island-detail.png) incele. Veriler varsa görüntülenir. Öne getir düğmesi açık olan ilgili masaüstü uygulamasına geçer. Claude Code isteğe bağlı bağlantı profili kullanır. Görsellerdeki görevler ve yüzdeler örnektir.
- **Odak** paneldeki sayaçla eşitlenir. 5, 15, 25 veya 50 dakika seç. Etkin süreyi değiştirmek için önce sıfırla.
- **Müzik** bağlantı kurduğunda Music veya Spotify’daki parçayı gösterir. Önceki, çal, duraklat ve sonraki komutlarını kullanabilirsin. macOS ilk bağlantıda Otomasyon izni isteyebilir.
- **Raf** için dosya ya da klasörü kapalı çentiğe veya açık panelin üzerine bırak. Ana Dock’un seçili çalışma alanına dosya yolu eklenir. Özgün dosya yerinde kalır. Dosya Rafı widget’ı ekli olmasa da kullanabilirsin.
- **Ayarlar → DockDock Island** altında özelliği açıp kapatabilir, imleçle açılmayı etkinleştirebilir, bitiş bildirimlerini kapatabilir ve görev adlarını gizleyebilirsin. Görev adlarını gizleme yalnızca Island için geçerlidir. İmleçle açılma başlangıçta kapalıdır. Yerel bitiş bildirimi üç saniye görünür ve açık paneli kesmez.

Bu sürümde yeni bir yapay zekâ API bağlantısı veya bilgisayar kontrolü yoktur. [Doğrulama notları](docs/inceleme.md) ve [1.0 öncesi kontroller](docs/yol-haritasi.md) geliştirme kapsamını açıklar.

## 0.9.3 · Ekranlar, araçlar ve kurtarma

**Widget’lar** sekmesinden Klasörler, Anımsatıcılar, Ses karıştırıcı ve Claude Code’u ekleyebilirsin. Güncelleme mevcut alanlarına bu kartları otomatik eklemez.

- **Ayarlar** bölümünde çalışan kopyanın yolu, sürüm ve izinler görünür. **Yedekle** çalışma alanlarını, ayarları, uygulama ve dosya yollarını JSON dosyasına yazar. **Geri yükle** dosyayı kontrol eder ve onaydan sonra mevcut düzeni ayrıca yedekler. Pano geçmişi ve görev bildirimlerinin etkinlik tercihleri korunur. Dosya içerikleri, hızlı notlar, sistem izinleri ve Anahtar Zinciri dışarı aktarılmaz. Yedekte özel yollar veya bağlantılar bulunabilir.
- **Her ekranda Dock göster** ile ikincil ekran başına çalışma alanı, kenar ve boşluk ayarla. Ana paneli takip etme seçeneği de var. Ekran yeniden bağlandığında düzeni donanım kimliğiyle eşleşir.
- **Kısayolları özelleştir** ile etkin komutları yeniden ata. **Dock’ta klavyeyle gezin** açıkken varsayılan ⌃⌥D menüsünde ok tuşlarıyla öğe seç, Return ile aç ve Esc ile kapat. Öndeki uygulamayı simgesine tıklayarak gizleme ve simge adlarını gösterme ayrı ayarlardır.
- **Klasörler** kartında veya sabitlenmiş klasörlerde alt klasörlere gir, bulunduğun klasörde ara, dosya sürükle ya da Finder’da göster. Pencere önizlemesine sağ tıklayarak pencereyi küçült, ortala, ekrana sığdır veya sağa ya da sola yerleştir. Bu komutlar Erişilebilirlik izni ve tekil pencere eşleşmesi ister.
- **Anımsatıcılar** bağlantısı açık işleri listeler. Yeni iş varsayılan listeye kaydedilir. Tamamlandı olarak işaretlemek sistemdeki kaydı günceller.
- **Ses karıştırıcı** varsayılan ses çıkışını seçer. Desteklenen aygıtlarda çıkış sesi ayarlanır. Music, Spotify ve VLC’nin kendi ses denetimleri ayrı ayrı bağlanabilir. macOS Otomasyon izni isteyebilir. Özellik diğer uygulamalara ve tarayıcı sekmelerine ayrı ses denetimi sağlamaz.
- **Şimdi çalıyor** kartında Music veya Spotify açıkken kendine ait UTF-8 LRC dosyasını seç. Geçerli satır ve bir sonraki satır oynatma konumunu izler. Şarkı değiştiğinde satırlar temizlenir. İnternetten söz alınmaz.
- **Temalar** bölümüne Grafit simgeler ve dört hareketli manzara eklendi. Kedi ve köpeğin gelişimi ayrı saklanır. Besle ve Oyna, her biri dakikada bir olmak üzere puan kazandırır. Beş puan bir seviye eder.
- **Dil** ayarını değiştirdikten sonra uygulamayı yeniden aç. Türkçe, İngilizce ve İspanyolca kullanılabilir. Tarih ve sayı biçimleri macOS bölgesel ayarlarına bağlıdır.

| Yosun | Tutulma |
| --- | --- |
| ![Yosun](docs/theme-kelp.png) | ![Tutulma](docs/theme-eclipse.png) |
| **Köz** | **Zirve** |
| ![Köz](docs/theme-cinder.png) | ![Zirve](docs/theme-alpine.png) |

### Görevler ve Claude Code

Codex, Antigravity ve Claude Code kartlarında izlenen bir görevin bitişi 90 saniye gösterilir. Bildirimler isteğe bağlıdır. Veri yoksa kota boş kalır. 15 dakikadan eski ölçümlerde uyarı gösterilir. Dört saniyelik kontrollerin arasına sığan kısa görevler kaçabilir.

Claude Code için kartı ekle, **Ayarlar → Claude Code** bölümünü genişlet ve **Bağlantı dosyasını oluştur** düğmesine bas. Kalan kota için profili oluşturmadan önce durum satırını etkinleştir. Ardından proje klasöründe çalıştır.

```sh
claude --settings "$HOME/Library/Application Support/DockDock/ClaudeCode/dockdock.json"
```

Bu profil mevcut Claude ayar dosyalarını değiştirmez. İsteğe bağlı durum satırı seçili oturumun durum satırını değiştirir. Oturum veya klasör adı, durum, zaman ve varsa kota bilgisi aynı klasörde saklanır. DockDock istem metnini kaydetmez. Uygulamayı taşırsan profili yeniden oluştur. Bağlantıyı kullanmamak için Claude Code’u profil argümanı olmadan başlat. Entegrasyon [Claude Code olaylarını](https://code.claude.com/docs/en/hooks) ve [durum satırı verilerini](https://code.claude.com/docs/en/statusline) kullanır.

## 0.9.2 · Dosya Rafı ve Odak

- **Widget’lar → Dosya Rafı** ile seçili çalışma alanına bir raf ekle. Dosya ve klasörleri raf simgesine veya açık karta bırak. **Ekle** ile Finder’dan da seçebilirsin. Adıyla ara, tıklayarak aç veya büyüteçle Finder’da göster. Dosyayı başka bir uygulamaya sürükleyebilirsin.
- Raf yerel dosya yollarını saklar. Aynı öğeyi yeniden bıraktığında listenin başına gelir. Eksi düğmesi yalnızca raftaki kaydı kaldırır. Bir dosya taşınmışsa eski kaydı kaldırıp yeni konumdan yeniden ekle. Widget’ı kaldırıp eklediğinde listen korunur.
- **Odak** çalışırken DockDock’u kapatsan da bitiş zamanı korunur. Duraklatılan oturum aynı sürede kalır. Uygulama kapalıyken biten oturum sonraki açılışta sessizce tamamlanmış görünür.
- Ayarlar başlığında çalışan sürüm numarası görünür.

[1.0 öncesi yol haritası ve açık kontroller](docs/yol-haritasi.md)

## 0.9.1 · Sıvı önizlemeler

Widget’lar ve uygulama simgeleri aynı açılış stilini kullanır. **Sıvı** seçiliyken kart simgeden yükselir ve alt köşeleri Dock’a doğru kıvrılır. **Yüzen kart** seçeneğinde kart ile Dock arasında boşluk kalır.

## 0.9.0 · Görevler ve kalan kota

Codex ve Antigravity açıkken Dock’ta ayrı kartlarla görünür. Kartlar tüm çalışma alanlarında başlangıçta etkindir. **Widget’lar** bölümünden her alan için ayrı ayrı kapatabilir veya açabilirsin. Bir kartı sürükleyerek yerini değiştir. Uygulamadan çıktığında kart gizlenir, yeniden açtığında eski yerine döner.

- Kartta ilk aktif görev, görev sayısı ve kalan 5 saatlik kota görünür. Antigravity kartında öncelik Gemini kotasındadır. Tıklayarak etkin görevleri, model gruplarını, haftalık kotayı, varsa yenilenme zamanını ve son veri saatini gör. Yüzde görevin ilerlemesini göstermez.
- Görev başlıkları ekranda görünür. Ekran paylaşmadan önce istersen **Widget’lar** bölümünden ilgili kartları kapat. Uygulama kapandığında veya kartı kaldırdığında izleme durur.
- Codex kartı yerel görev kayıtlarından ve oturum günlüklerindeki son kota bildiriminden beslenir. Kayıt yeni değilse **Son veri** saatini dikkate al. Kota penceresi sona erdiğinde yeni bir ölçüm gelene kadar yüzde boş kalır.
- Antigravity görevleri yerel özetlerden gelir. Kota için [Google Antigravity CLI](https://antigravity.google/docs/getting-started/?app=antigravity&tab=cli) ve açık bir oturum gerekir. DockDock, Google imzalı `agy` aracını kendi Tools dizininde, `~/.local/bin`, `/opt/homebrew/bin` veya `/usr/local/bin` altında arar. [Kota sorgusu](https://antigravity.google/docs/cli/commands/usage/) Google hizmetine bağlanır ve CLI oturumunun kotalarını döndürür. Masaüstü ve CLI hesapları farklıysa değerler değişebilir.
- Çalışan uygulamalar bölümünde ikinci bir otomatik simge eklenmez. Elle sabitlediğin simgeler ve **Kod araçları** listesi korunur.

## 0.7.2 · Canlı pencere önizlemeleri

**Ayarlar → Pencere önizlemeleri** bölümünde Dock simgeleri ve pencere değiştirici için ayrı ayrı **Kapalı**, **Sabit** veya **Canlı** seç. İlk kullanımda **Ekran kaydı izni iste** düğmesine bas ve macOS’ta DockDock’a izin ver. Sistem isterse uygulamayı yeniden aç. Önceki sürümde açtığın küçük resimler **Sabit** olarak kalır.

- **Dock simgeleri** için Canlı’yı seçip imleci çalışan bir uygulamanın simgesi üzerinde beklet. İlk kareler hazırlanırken imleci simge üzerinde tut. Uygulama adıyla önizleme tek kartta açılır. En fazla sekiz pencereyi yatay kaydırarak inceleyebilirsin.
- **Pencere değiştiricide** Liste, Kartlar ve Izgara düzenlerinde küçük resimler görünür. Sıkı, Simgeler ve Odaklı düzenlerinde üstte seçili pencerenin önizlemesi yer alır. Ok tuşlarıyla veya imleçle başka bir pencere seç. Ayarlar’daki **Pencere değiştiriciyi aç** düğmesiyle kısayol ayarlamadan deneyebilirsin.
- **Yeşil nokta** canlı görüntünün geldiğini belirtir. En fazla dört görünür kart saniyede 15 kareye kadar güncellenir. Seçilen karta öncelik verilir. Diğer görünür kartlar sabit kalır. Önizleme kapanınca yayın durur.
- DockDock sesi almaz, görüntüleri diske yazmaz ve ağ üzerinden paylaşmaz. Küçültülmüş pencereler ve diğer masaüstleri listeye alınmaz. Görüntü alınamazsa uygulama simgesi veya sabit küçük resim görünebilir.

Aşağıda aynı kart açıkken DockDock’un kendi örnek penceresinde yapılan sekme değişimi görülüyor.

| Ayarlar | Temalar |
| --- | --- |
| ![Canlı ayarlar kartı](docs/live-settings.png) | ![Sekme değiştikten sonra aynı kart](docs/live-themes.png) |

## 0.6.0 · Özel widget’lar ve pencere düzenleri

**Widget’lar → Yeni widget** ile seçili çalışma alanına bir kart ekle. Adını yaz, rengini ve türünü seç. Üst bölümdeki önizleme düzenleme sırasında güncellenir. Aynı türden birden fazla kart oluşturabilirsin.

| Tür | Neyi seçebilirsin? |
| --- | --- |
| Kısayol grubu | Uygulamalar, dosyalar, klasörler ve HTTP veya HTTPS adresleri. Bir öğeye tıklayarak aç. |
| Geri sayım | Hedef tarih ve saat. Kart, kalan süreyi ve hedefe ulaşıldığını gösterir. Alarm kurmaz. |
| Dünya saati | Şehre göre saat dilimi. Karta tıklayarak yerel tarihi de gör. |
| Sistem | CPU, RAM, pil, boş alan, indirme ve yükleme. İlk iki seçimin Dock’ta, tüm seçimlerin ayrıntı panelinde görünür. |

**Widget’larım** bölümünde kartı tıklayarak Dock’a sabitle veya panelden kaldır. Üç nokta menüsünden düzenle, çoğalt ya da sil. Silme işlemi gruptaki dosyaları etkilemez. Tanımlar, yerel yollar ve web adresleri aynı çalışma alanının ayarlarında saklanır.

![Örnek özel kartların yer aldığı galeri](docs/widget-studio.png)

Pencere değiştiricide **Liste**, **Sıkı**, **Kartlar**, **Izgara**, **Simgeler** ve **Odaklı** görünümleri kullanılabilir. Ayarlar’dan veya doğrudan panelin üstünden seç. Kısayolu tekrar kullanarak sıradaki pencereye geç. Ok tuşlarıyla gezin, Return ile seç, Esc ile kapat. Aşağıdaki önizlemede örnek pencereler kullanıldı.

| Kısayol grubu | Pencere değiştirici |
| --- | --- |
| ![Kısayol grubu düzenleme](docs/widget-group.png) | ![Örnek ızgara görünümü](docs/window-grid.png) |

## 0.5.0 · Takvim, Odak ve Kod araçları

- **Takvim** kartında bir güne tıklayarak o günün etkinliklerini göster. Sağ üstteki takvim düğmesiyle yedi günlük listeye dön. Noktalar etkinlik olan günleri belirtir. Ay görünümü izin vermeden de çalışır.
- **Odak** kartında 5, 15, 25 veya 50 dakika seç. Başlat, duraklat ve kaldığın yerden devam et. Süre dolunca sayaç 00:00’da bekler. Süreyi değiştirmek için devam eden oturumu sıfırla. Saat ve Kestirmeler aynı sayacı yönetir.
- **Kod araçları** kartı öndeki, gizli ve arka plandaki desteklenen uygulamaları gösterir. Codex, Claude, Cursor, Xcode, VS Code ve diğer desteklenen editörleri listeden öne getirebilirsin. Uygulama durumu macOS üzerinden alınır. Sohbet, terminal ve görev içeriği okunmaz. Kart, Kod alanına bir kez eklenir. Kaldırırsan yeniden eklenmez.
- Widget galerisindeki çubuk, seçili ekran ve simge boyutuna göre kullanılabilir alanı gösterir. Üstteki panelde bir widget’a tıklayarak masaüstündeki kartı açabilirsin.

## Widget ve önizleme açılışı

**Ayarlar → Widget ve önizleme açılışı** bölümünde animasyonların üzerine gelerek hareketi izle. Bir stile tıklayarak tüm alanlara uygula. Aşağıdaki örnekler DockDock’un saat ve takvim kartları ile kendi hareket eğrileri kullanılarak yavaşlatılmıştır.

| Bitişik | Sıvı | Yüzen kart |
| --- | --- | --- |
| ![Bitişik](docs/open-joined.gif) | ![Sıvı](docs/open-liquid.gif) | ![Yüzen kart](docs/open-floating.gif) |

- **Sıvı** stilinde kartın tabanı simge veya widget genişliğinden başlayıp kart boyunca genişler. Kısa panellerde birleşim Dock’un köşelerinde biter. Başlık ve denetimler kendi boyutlarında görünür. Açılış 0,48 saniye, kapanış 0,22 saniye sürer. Animasyonu tekrar görmek için ayarlardaki Sıvı kartını tıkla.
- Masaüstündeki widget’a tıkla. Başka karta tek tıkla geç. Aynı karta yeniden tıklayarak, dışarı tıklayarak veya Esc ile kapat. Hareketi Azalt açıksa sadece saydamlık değişir.
- **Ayarlar** bölümünde saatin saniyelerini, çalışan uygulama işaretini, tam ekran davranışını ve sistem ölçüm aralığını seç. Oturum açınca başlatma kullanacaksan önce uygulamayı kalıcı konumuna taşı.
- **Temalar** bölümünden alan başına simge paketi ve evcil hayvan seçebilirsin. Klasörden simge almak için sabitlenmiş uygulamanın dosya adıyla eşleşen PNG veya ICNS kullan. Örneğin Safari.app için Safari.png. Yerel simge yolu saklanır, simge taşındığında özgün görünüm kullanılır. Kedi veya köpek seçersen aynı bölümdeki Besle ve Oyna düğmelerini dene.
- **Widget’lar** bölümünden CPU grafiği, ağ hızı, sistem halkaları, pano geçmişi ve pencere değiştiriciyi ekleyebilirsin.

### Pano ve pencere kısayolları

Pano geçmişi ilk açılışta kapalıdır. Açarsan bundan sonra kopyalanan en fazla 20 metin, HTTP(S) bağlantısı veya görsel yalnızca bellekte tutulur. Metin sınırı 32 KiB, PNG veya TIFF sınırı 3 MB. Gizli veya geçici olarak işaretlenen içerikler atlanır. Bu işaretler her uygulamada bulunmaz ve geçmiş hassas bilgiler içerebilir. Geçmişi kapatınca veya uygulamadan çıkınca saklanan öğeler silinir. **⌃⌥V** ile ara ve tekrar kopyalamak için bir öğeye tıkla.

Pencere değiştirici için **⌃⌥Tab** veya **⌥Tab** kısayolunu Ayarlar’dan açabilirsin. Açık masaüstündeki görünür pencereler listelenir. Sabit modda ilk 12 uygun pencere için küçük resim gösterilebilir. Belirli bir pencereyi öne getirmek için Erişilebilirlik gerekir. Bu izin yoksa uygulama öne gelir. Bu seçenekler varsayılan olarak kapalıdır.

## 0.3.0 ile gelenler

- Menü çubuğundan **Temalar** bölümünü aç. Kutup Işıkları, Sakura, Piksel, Plak, Yosun, Tutulma, Köz ve Zirve temaları panelin dış kenarına hareketli bir sahne ekler. Arkadaki pencereleri sahnenin içinden tıklayabilirsin. Hareketi Azalt veya Düşük Güç Modu etkinse sahneler sabit kalır. **Ayarlar → Tema hareketleri** ile de durdurabilirsin.
- **Görünürlük** menüsünde **Hep göster**, **Çakışınca gizle** ve **Otomatik gizle** seçenekleri bulunur. Çakışma modu öndeki uygulamanın pencere sınırlarını kontrol eder. Ekranın kullanılabilir alanında, panelin bulunduğu kenarın ortasına imleci götürerek geri getirebilirsin.
- Bir uygulama simgesinde beklediğinde adı görünür. Büyütme imlecin konumuna göre komşu simgelere yayılır.
- Paneldeki bir kısayolu veya widget’ı panelin Çöp Sepeti simgesine bırakarak kaldırabilirsin. Bu işlem dosya silmez.

![Hareketli temalar ve diğer seçenekler](docs/themes.png)

### Pencere seçimi

Bir önizlemeye tıkladığında ilgili pencerenin öne gelmesi için **Erişilebilirlik** izni gerekir. Bu izin yoksa veya pencere tekil olarak eşleştirilemezse DockDock uygulamayı etkinleştirir.

## Kullanım

- Açılışta masaüstü paneli görünür. Soldaki **DockDock simgesinden** veya menü çubuğundan ayarlara ulaşabilirsin. Ayar penceresini kapatmak paneli kapatmaz.
- **Günlük**, **İş** ve **Kod** ile başla. Alan seçmek için ilk simgeyi tıkla veya **⌃⌥W** ile sıradakine geç. **Ayarlar** altında **⌃⌥1–9** kısayollarını ayrıca açabilir, her alana numara atayabilirsin. Kullanımda olan bir numarayı seçmek iki alanın kısayollarını değiştirir. macOS tarafından kaydedilemeyen tuşlar Ayarlar’da listelenir.
- **Uygulamalar → Ekle** menüsünden uygulama, dosya, klasör veya HTTP(S) bağlantısı sabitle. Mevcut macOS Dock’undaki uygulamaları yeni bir alana aktarabilirsin. İçe aktarma macOS ayarlarını değiştirmez.
- **Widget’lar** galerisinde bir karta tıklayarak onu ekle veya çıkar. Uygulamaları ve kartları panelin içinde sürükleyerek sırala. Masaüstündeki panelde kartı tıklayarak ayrıntılarını aç. Dosya veya web bağlantılarını doğrudan panele bırakabilirsin.
- Uygulama simgesine sağ tıklayarak sabitlemeyi kaldırabilir, çalışan uygulamayı gizleyebilir veya kapatabilirsin. Sabitlemeyi kaldırmak diskte dosya silmez. Açık uygulamalar ayrı grupta görünebilir.
- Paneldeki ince ayırıcıları sürükleyerek simgeleri boyutlandır. Sağ tık menüsüyle konumu, büyütmeyi ve otomatik gizlemeyi ayarla. Panel sığmadığında önce simgeler küçülür, sonra kaydırma devreye girer.
- **Temalar** bölümünde alan başına 14 görünümden birini seç. Piksel ve Plak temalarında bazı uygulamalar için özel çizimler bulunur. Diğer uygulamalar kendi simgelerini kullanır.
- **Ayarlar** tüm alanların ekranını, kenarını, boşluğunu ve büyütmesini yönetir. Otomatik gizlemede imleci seçilen kenarın ortasına götür. Tek ekranı veya her ekranda ayrı bir paneli seçebilirsin. macOS Dock’unu otomatik gizlemek için aynı sayfadaki sistem ayarları bağlantısını kullanabilirsin.

![DockDock widget galerisi](docs/dockdock.png)

### 26 yerleşik widget

| Kart | İşlev |
| --- | --- |
| Şimdi çalıyor | Music veya Spotify’a isteğe bağlı bağlanır. Oynatıcı açıkken önceki, başlat, duraklat ve sonraki komutları kullanılabilir. |
| Takvim | Ay görünümü, seçili gün ve yedi günlük etkinlik listesi |
| Saat | İstanbul, Londra, New York ve Tokyo saatleri, odak süresi ve kronometre |
| Hava durumu | Şehir seçimi, sıcaklık, rüzgâr ve nem |
| Su takibi | Her gün sıfırlanan bardak sayacı |
| Odak | 5, 15, 25 veya 50 dakika ve yeniden açılışta korunan oturum |
| Codex, Antigravity, Claude Code | Aktif görevler, kalan kotalar ve yenilenme zamanı |
| Kod araçları | Desteklenen açık geliştirme uygulamalarını gösterir ve öne getirir. |
| Bellek, pil, depolama | Sistem verileri. Bellek oranı etkin, sabitlenmiş ve sıkıştırılmış sayfalardan hesaplanan bir tahmindir. |
| Kestirmeler | Sistem Ayarları, odak sayacı, Hesap Makinesi ve Etkinlik Monitörü |
| İndirilenler | En son değişen yedi öğe |
| Anımsatıcılar | Açık işleri listeleme, ekleme ve tamamlama |
| Ses karıştırıcı | Çıkış aygıtı ve desteklenen oynatıcıların sesleri |
| Klasörler | Dosyalarda arama, gezinme ve sürükleme |
| Dosya Rafı | Çalışma alanına özel dosya ve klasörler, arama, sürükleme ve Finder’da gösterme |
| Renk seçici | Ekrandan renk örnekleme ve HEX kodunu kopyalama |
| Hızlı not | Bu Mac’te saklanan ortak not |
| CPU grafiği, sistem halkaları, ağ hızı | Son 30 işlemci örneği, işlemci ve bellek oranı, en ile başlayan ağ arayüzlerinde saniye başına aktarılan veri |
| Pano geçmişi | İsteğe bağlı arama, türe göre süzme ve tekrar kopyalama |
| Pencere değiştirici | Görünür uygulama pencereleri, sabit ve canlı önizlemeler |

## Derleme

macOS 14 veya üzeri, Xcode 16 veya üzeri gerekir.
Xcode’da `Package.swift` dosyasını açabilir veya terminalde aşağıdaki komutları çalıştırabilirsin.

```sh
swift test
Scripts/build.sh
open dist/DockDock.app
```

Intel ve Apple Silicon içeren tek paket için her iki hedefi destekleyen bir Xcode sürümüyle
`UNIVERSAL=1 Scripts/build.sh` çalıştır. Betik simgeyi Swift ile üretir. Sertifika yapılandırılmadığında geçici imza kullanılır. Geçici imzalı uygulama değişince macOS tekrar izin isteyebilir.

`MODE=debug Scripts/build.sh` ayrı bir **DockDock Debug** paketi üretir. Bu paketin izinleri ayrı yönetilir. Günlük kullanım için `dist/DockDock.app` dosyasını aç.

### 0.7.3 · Yerel güncellemelerde aynı imzayı kullanma

Apple Development sertifikan varsa ilk yerel derlemeden önce bir kez `Scripts/configure-signing.sh` çalıştır. Birden fazla sertifika varsa istediğin Apple Development kimliğinin 40 karakterlik parmak izini argüman olarak ver. Seçim yalnızca bu bilgisayardaki `.local/signing-identity` dosyasına yazılır. Özel anahtar Anahtar Zinciri’nde kalır.

`Scripts/build.sh` sonraki derlemelerde bu sertifikayı kullanır. Sertifika bulunamazsa veya imzalı güncelleme önceki kimlikle eşleşmezse mevcut paket korunur. Geçici imzadan ilk geçişte ekran kaydı gibi izinleri tekrar onaylamak gerekebilir. Uygulama izin kayıtlarını değiştirmez.

`Scripts/source.sh` ile yalnızca kaynakları içeren bir ZIP oluştur. [Katkı rehberi](CONTRIBUTING.md) test ve hata bildirimi adımlarını açıklar.

`Scripts/archive.sh` mevcut uygulamayı imzasıyla birlikte ve kaynak kodunu tek ZIP içinde paketler. Apple Development yerel geliştirme içindir. Herkese açık dağıtım için Developer ID imzası ve Apple noter onayı ayrıca gerekir.

## Veri ve katkı

Ayarlar `~/Library/Application Support/DockDock/config.json` içinde yerel tutulur.
Dosya yolları ve web adresleri bu dosyada düz metindir. Kişisel ayar dosyanı hata raporlarına ekleme.
Hızlı not, Odak oturumu, su sayacı ve varsa seçilen şehir macOS kullanıcı tercihleri içinde saklanır. Notlar şifreli bir kasa değildir. Takvim, İndirilenler ve müzik erişimleri ilgili özelliği kullandığında macOS izni gerektirebilir.
Hava durumu özelliği bağlanmayı seçtiğinde girdiğin şehri ve o şehrin koordinatlarını [Open-Meteo](https://open-meteo.com/) hizmetine iletir. Cihazın konumunu almaz. Kart etkinken verileri yaklaşık 30 dakikada bir yeniler. Bağlantıyı kesmek için kartı açıp şehri unut. Veriler [Open-Meteo](https://open-meteo.com/en/docs) ve [GeoNames](https://www.geonames.org/) tarafından [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) ile sağlanır. Ücretsiz servis ticari olmayan kullanım içindir. Ticari bir dağıtım hazırlıyorsan [servis koşullarını](https://open-meteo.com/en/terms) incele.

DockDock kullanıcı hesabı, telemetri, abonelik veya üçüncü taraf çalışma zamanı gerektirmez.
Bir öğe açıldığında macOS ilgili uygulamayı veya varsayılan tarayıcıyı çağırır.

Uygulama kodu [Sources/DockDock](Sources/DockDock) altındadır. Davranış değişiklikleri için
[model testlerini](Tests/DockDockTests) güncelle. Arayüz metinlerinin Türkçe, İngilizce ve İspanyolca karşılıklarını birlikte ekle.
Uygulama simgeleri kullanıcının Mac’inden çalışma anında alınır.

[İnceleme notları ve sürüm kapsamı](docs/inceleme.md) · [GNU GPL v3.0 only](LICENSE)

## English

DockDock 0.9.7 shows active tasks and now-playing metadata below the MacBook camera without a click. Select Music or Spotify once in the Music tab. Task titles are visible by default when the associated agent widget is enabled. Use **Hide task names in the Island** before sharing your screen. The live rows can be disabled independently of the full panel. Images use sample data.

Clone the repository and run `Scripts/build.sh` on a Mac with Xcode. Open `dist/DockDock.app`. This is a source release. No personal signing identity or prebuilt application is included.

Version 0.9.6 keeps tab positions stable and anchors the animated reveal to the camera. Click the centre to open the current activity or resume the last tab when idle.

Version 0.9.5 adds a ten-tab Island with pinning, menu-only mode, customizable tab order, calendar, reminders, local to-dos, notes, snippets and adjustable Pomodoro cycles. ESPN scores and Yahoo Finance charts are opt-in. Local notes, snippets and tasks are stored in plain text outside the layout backup.

DockDock Island adds a compact display around the MacBook camera. Click the left side to inspect active tasks and remaining quotas. The right side opens the focus timer, music controls or file shelf. Drop files on the Island to add them to the main workspace’s shelf. On displays without a camera cutout, choose **Open Island** from DockDock’s menu bar item. Settings include hover, private task names and short task completion notices.

DockDock is a native SwiftUI and AppKit launcher for macOS 14+. It offers workspaces, pinned items, running apps, 14 themes, 26 built-in widgets and a custom widget builder. Open Widgets → New widget to create shortcut groups, countdowns, world clocks or a system monitor. The window switcher has six layouts. Repeat its shortcut to cycle, use the arrows to move and press Return to select. Build with `Scripts/build.sh`, then open `dist/DockDock.app`. Use the first icon or Control–Option–W to switch workspaces. The menu bar item reopens settings. The panel runs on one display or across multiple displays and leaves the system Dock settings intact. For consistent local signing, run `Scripts/configure-signing.sh` once with an Apple Development identity in your keychain. Unconfigured builds use ad hoc signing. Local builds are not notarized. UI languages are Turkish, English and Spanish.

Settings offers three shared opening styles for widgets and app previews, a running indicator, system sampling frequency, and optional shortcuts. Clipboard history (Control–Option–V) is off by default. It stores up to 20 new items in memory, may include sensitive information and clears when disabled or on quit. The window switcher (optional Control–Option–Tab or Option–Tab) has a separate thumbnail setting.

The Themes menu includes icon packs, a cat or dog companion and eight animated scenes. Use Visibility to show the dock at all times, dodge overlapping windows or auto-hide. Hover thumbnails are off by default. Enable them under Settings and grant Screen Recording to see on-screen windows. Accessibility is optional for focusing an individual window. DockDock keeps thumbnails in memory only.

Copyright © 2026 DockDock contributors. Distributed under GPL-3.0-only, without warranty.
