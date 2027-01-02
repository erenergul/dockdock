# DockDock kullanım rehberi

[Proje sayfası](../README.md)

## İlk adımlar

- Açılışta masaüstü paneli görünür. Soldaki **DockDock simgesinden** veya menü çubuğundan ayarlara ulaşabilirsin. Ayar penceresini kapatmak paneli kapatmaz.
- **Günlük**, **İş** ve **Kod** ile başla. Alan seçmek için ilk simgeyi tıkla veya **⌃⌥W** ile sıradakine geç. **Ayarlar** altında **⌃⌥1–9** kısayollarını ayrıca açabilir, her alana numara atayabilirsin. Kullanımda olan bir numarayı seçmek iki alanın kısayollarını değiştirir. macOS tarafından kaydedilemeyen tuşlar Ayarlar’da listelenir.
- **Uygulamalar → Ekle** menüsünden uygulama, dosya, klasör veya HTTP(S) bağlantısı sabitle. Mevcut macOS Dock’undaki uygulamaları yeni bir alana aktarabilirsin. İçe aktarma macOS ayarlarını değiştirmez.
- **Widget’lar** galerisinde bir karta tıklayarak onu ekle veya çıkar. Uygulamaları ve kartları panelin içinde sürükleyerek sırala. Masaüstündeki panelde kartı tıklayarak ayrıntılarını aç. Dosya veya web bağlantılarını doğrudan panele bırakabilirsin.
- Uygulamayı açmak veya öne getirmek için simgesine tıkla. Uygulama öndeyken tekrar tıklarsan etkin pencere küçülür. Sonraki tıklama aynı pencereyi geri getirir. Erişilebilirlik izni yoksa veya pencere küçültülemiyorsa uygulamanın tüm pencereleri gizlenir. Bu davranışı **Ayarlar → Simgeye tekrar tıklayınca etkin pencereyi küçült** seçeneğinden kapatabilirsin.
- Uygulama simgesine sağ tıklayarak sabitlemeyi kaldırabilir, çalışan uygulamayı gizleyebilir veya kapatabilirsin. Sabitlemeyi kaldırmak diskte dosya silmez.
- **Tam ekranda DockDock’u gizle** varsayılan olarak açıktır. Tam ekrana geçtiğinde o ekrandaki panel ve çentik gizlenir. Çıktığında masaüstü için seçtiğin görünürlük ayarı yeniden geçerli olur. Otomatik gizleme ayrı bir ayardır ve varsayılan olarak kapalıdır.
- **DD simgesinin altındaki yatay çizgi** görünür uygulama pencerelerini küçültür. Küçültmeyi desteklemeyen uygulamaları gizler. Tekrar basarsan yalnızca bu işlemle küçültülen veya gizlenen pencereler geri gelir. Arada bir uygulamanın simgesine tıklarsan sadece o uygulamayı geri getirirsin.
- **DD → Simgeleri sırala…** menüsü Uygulamalar listesini açar. Sabit simgeleri, açık uygulamaları ve widget’ları aynı listede sürükle veya oklarla taşı. Doğrudan Dock üzerinde de sıralayabilirsin. Sabitlenmemiş bir uygulama kapandığında kaybolur ve yeniden açıldığında bu çalışma alanındaki yerine döner. Raptiyeye tıklarsan kapalıyken de görünür.
- **+N** menüsündeki uygulamaları da sıralama listesinde bulabilirsin. Hepsinin Dock üzerinde görünmesi için **Ayarlar → Açık uygulamaları dört simgeden sonra grupla** seçeneğini kapat.
- Paneldeki ince ayırıcıları sürükleyerek simgeleri boyutlandır. Sağ tık menüsüyle konumu, büyütmeyi ve otomatik gizlemeyi ayarla. Panel sığmadığında önce simgeler küçülür, sonra kaydırma devreye girer.
- **Temalar** bölümünde alan başına 25 görünümden birini seç. **Liquid Glass** seçiliyken üstteki **Şeffaflık** sürgüsü Dock ve panellerin arka planını değiştirir. Her çalışma alanı kendi ayarını hatırlar. macOS’ta saydamlığı azaltma açıkken arka plan opak kalır. Piksel ve Plak temalarında bazı uygulamalar için özel çizimler bulunur. Diğer uygulamalar kendi simgelerini kullanır.
- **Ayarlar** tüm alanların ekranını, kenarını, boşluğunu ve büyütmesini yönetir. Otomatik gizlemede imleci seçilen kenarın ortasına götür. Tek ekranı veya her ekranda ayrı bir paneli seçebilirsin.
- **Ayarlar → macOS Dock’unu gizle** varsayılan olarak kapalıdır. Menü çubuğundaki **Görünürlük** menüsünden de açabilirsin. Bu seçenek macOS’un otomatik gizleme özelliğini açar ve imleç ekran kenarına geldiğinde sistem Dock’unun görünmesini en az bir saat geciktirir. Açıkken pencereler macOS Dock’undaki uygulama simgelerine küçülür. Değişiklik uygulanırken sistem Dock’u kısa süreliğine yeniden başlar. **⌥⌘D** ile sistem Dock’unu elle gösterip gizleyebilirsin. Seçeneği kapattığında veya DockDock’tan çıktığında önceki ayarların geri gelir. Bu sırada elle değiştirdiğin değerler korunur.

![DockDock widget galerisi](dockdock.png)

## Kurulum ve güncellemeler

İlk açılışta Dock konumunu ve kart stilini seç. Yalnız ihtiyacın olan izinleri aç. Menü çubuğundan **Kurulum rehberi…** ile aynı adımlara dönebilirsin. Pencere yönetimi için macOS’ta **Gizlilik ve Güvenlik** bölümündeki erişim iznini onayla. macOS 27.0’da bu bölüm **Aygıt Denetimi ve Veri Erişimi** adını taşır. Anahtar açıkken uygulama izin alamıyorsa **Yeniden denetle** ile kontrol et. Eski imza kaydı kalmışsa listeden yalnızca DockDock’u kaldır, **Finder’da göster** ile çalışan kopyayı bulup yeniden ekle. **Ayarlar → Güncellemeleri otomatik denetle** ile yeni sürümleri takip edebilirsin. Yerel derlemeler GitHub’ı günde bir kez kontrol eder ve kurulum seçimini sana bırakır. Sparkle içeren dağıtım paketlerinde güncellemeler uygulama içinden kurulur.

## Tema atölyesi

**Temalar → Tema galerisi** altında altı tasarım bulabilirsin. Birine tıklayarak etkin alana uygula. **Geri al** önceki yüzeyi geri yükler. **Topluluk temalarını yenile** yalnızca isteğin üzerine projenin GitHub deposundaki temaları getirir. Galeri, geçerli renk ve boyut değerleri içeren veri dosyalarını kabul eder.

**Temalar → Tema atölyesi → Özel yüzey** altında başlangıç ve bitiş renklerini seç. Köşe, gölge ve şeffaflığı canlı önizlemede ayarla. Özel yüzeyi kapatmak bu alandaki renk ve biçim ayarlarını sıfırlar.

**Paylaş…** tema adını, yüzeyi, cam şeffaflığını ve hareket tercihini bir JSON dosyasına kaydeder. Sabitlenmiş uygulamalar, notlar ve hesap bilgileri bu dosyaya girmez. **İçe aktar** seçili çalışma alanının görünümünü değiştirir. Hareket tercihi tüm çalışma alanları için geçerlidir.

## Asistan

### Doki ile konuş

**⌥ Option’a iki kez basıp bırak** veya menü çubuğundan **DockDock → Doki ile konuş** seçeneğini kullan. İlk kullanımda macOS mikrofon ve konuşma tanıma izni ister. Konuşma dili için Asistan panelindeki dil seçimini kullan. Doki yalnızca cihaz içi tanımayı destekleyen dillerde çalışır.

- **Dinliyorum** yazısını ve kırmızı noktayı görünce konuş. Çentikte ses seviyeni ve tanınan kelimeleri görürsün. “25 dakika odak başlat” diyerek dene.
- Konuşman bitince kısa bir süre bekle. Hemen göndermek için kırmızı kareye tıkla veya tekrar iki kez ⌥ bas. **×** ile iptal edebilirsin.
- Basit komutlar otomatik çalışır. Birden fazla adım, modelin önerdiği planlar ve “Hey Doki” ile verilen Mac komutları için önce onay istenir. Sonuçtaki hoparlör düğmesi metni okur. Mikrofon düğmesi yeni bir komut başlatır.
- **Ayarlar → Doki** bölümünde çift Option kısayolunu kapatabilir, **Sonuçları seslendir** ve **“Hey Doki” ile uyandır** seçeneklerini ayrı ayrı açabilirsin. Son iki seçenek varsayılan olarak kapalıdır.

**“Hey Doki” açıkken mikrofon arka planda çalışır.** Menü çubuğundaki turuncu mikrofon beklemeyi, kırmızı dalga komut dinlemeyi gösterir. Çentiği kapatınca bekleme yeniden başlar. Tamamen durdurmak için menüden **Hey Doki’yi kapat** seçeneğini kullan. Ekran kilitlendiğinde Doki dinlemeyi durdurur. DockDock ses kaydı saklamaz. Ses tanıma Mac’te çalışır. Varsayılan model Apple Intelligence’tır. **Dil, ses ve model** bölümünde Ollama, LM Studio, OpenAI, Anthropic veya Gemini seçebilirsin. Anahtarını Asistan panelinde kaydet. Bulut hizmetlerinde gönderilecek metin ve ekler için her defasında onay gerekir. API ücreti oluşabilir.

**Son üç yanıtı anımsa** seçeneği son üç soru ve yanıtın sınırlı bir bölümünü geçici bellekte tutar. Model değişiminde geçmiş başka bir modele gönderilmez. On dakika sonra, ekran kilitlendiğinde veya **Unut** seçildiğinde silinir. Pencere görüntüleri hafızaya eklenmez.

**“Ekranıma bak, burada hangi düğmeye basmalıyım?”** dediğinde ön plandaki uygulamanın pencere adını ve kullanılacak modeli görürsün. Onaylarsan bir kare alınır. Çentikteki yanıt bilgi verir. Bir düğmeyi tıklamak için Asistan panelindeki Ekran rehberini kullan.

**Kişisel komutlar** bölümünde bir ad ver ve her satıra bir komut yaz. Örneğin “Çalışmaya başlayalım” için `Safari aç`, `Codex aç` ve `25 dakika odak başlat` satırlarını kaydet. En fazla beş adım ekleyebilirsin. Adı söylediğinde planı incele. Uygun adımlarda **Sesle** düğmesine basıp “Evet, devam et” veya “İptal” de. Hassas işlemlerde düğmeyle onay gerekir.

### Asistan paneli

Menü çubuğundaki **DockDock → Asistan…** seçeneğini kullan veya **Widget’lar** bölümünden Asistan’ı sabitle. **Ayarlar → Asistan kısayolu** açılırsa varsayılan tuşlar **⌃⌥A** olur.

**Mac komutu** sekmesinde yazıp Enter’a bas. Ses için dili seç, mikrofona dokun, konuşup durdur. Tanınan metni düzeltip ok düğmesine bas. Dinleme en fazla 30 saniye sürer. Mikrofon ve Konuşma Tanıma izinleriyle seçili dilde cihaz içi tanıma gerekir. Yazılı komutlar için bu izinler veya API anahtarı gerekmez.

| Örnek komut | Sonuç |
| --- | --- |
| 25 dakika odak başlat | 1–60 dakika arası bir oturum başlatır. “Odağı duraklat” ve “Odağa devam et” ile yönet. |
| Kod çalışma alanına geç | Kendi alanının adını kullan. |
| Spotify’ı aç ve sesi yüzde 30 yap | Uygulamayı açar ve desteklenen sistem ses çıkışını ayarlar. |
| Safari’yi sola al | Pencereyi sola taşır. Sağa alma, ortalama, küçültme ve ekrana sığdırma da var. |
| Safari ve Codex’i yan yana aç | İki farklı uygulamanın pencerelerini yerleştirir. |
| Codex limiti | Kalan kota ve etkin görevleri gösterir. Antigravity ve Claude için de deneyebilirsin. |
| GitHub Actions neden hata verdi | GitHub kartındaki açık deponun son çalışmasına ve varsa hata açıklamalarına bakar. |
| Yarınki toplantılarımı göster | Bağlı takvimdeki yaklaşan toplantıları listeler. |
| Not al Sunumu kontrol et | Hızlı nota satır ekler. |
| Hatırlat 18:30 Alışveriş | Anımsatıcılar’a kayıt ekler. Saati atlayabilirsin. |
| Panodaki metni Türkçeye çevir | Çeviri kartını pano metniyle açar. |
| Son PDF’i aç | İndirilenler’de en son değişen PDF’i açar. |
| Buraya yaz Merhaba | Ön plandaki uygulamanın adını ve metni gösterir. Onaylarsan desteklenen metin alanındaki seçimi değiştirir. |
| Aşağı kaydır | Öndeki uygulamaya kaydırma olayı gönderir. |

### Birden fazla komutu çalıştırma

**Mac komutu** sekmesinden **Çok adımlı örnek** düğmesine bas. Metni düzenleyip Enter’a basınca adım listesini görürsün. Örneğin “Kod alanına geç, ardından 25 dakika odak başlat sonra Codex limiti” üç adım oluşturur. Alan adı Mac’indeki adla eşleşmeli.

- En fazla beş komutu “sonra” veya “ardından” ile ayır. Bu yöntem model gerektirmez. “Not al”, “Hatırlat” veya “Buraya yaz” ile başlayan metinler tek komut olarak ele alınır.
- Uygulama açma, pencereleri yerleştirme, ses, müzik, odak, takvim ve ajan kotaları için **Apple ile planla** seçeneğini de kullanabilirsin. Bu seçenek cihaz içi model hazır olduğunda görünür. “Sesi yüzde 35 yap ve 15 dakika odak başlat” ile dene.
- Adımları, hedef uygulamaları ve sayıları kontrol et. **Onayla ve çalıştır** listeyi başlatır. **Vazgeç** listeyi kapatır. Hata veya iptal durumunda kalan adımlar durur. Tamamlanan işlemler geri alınmaz.
- Bir metin alanında değişiklik yapma ve ekran rehberindeki tıklama ayrı onay gerektirir. Bunlar plana eklenmez.

### Model ve ekran rehberi

**Yapay zekâ** sekmesinde sağlayıcıyı seç. Apple Intelligence için macOS 26 ve hazır cihaz içi model gerekir. Ollama veya LM Studio kullanıyorsan yerel sunucuyu aç ve yüklediğin modelin kimliğini yaz. OpenAI, Anthropic ve Gemini için ilgili hizmetin anahtarını kaydet. Anahtarlar macOS Anahtar Zinciri’nde saklanır. Çöp kutusu seçili sağlayıcının anahtarını siler.

**Ekran rehberi** için **Pencereleri getir** düğmesine bas, bir pencere seç ve tek karelik önizlemeyi kontrol et. “Kaydet düğmesi nerede?” gibi bir soru sor. Apple modeli pencere metnini cihazda okur. Diğer sağlayıcılar için görüntü destekleyen bir model seç. **Göster** hedefi iki saniye işaretler. **Hedefi doğrula** ile denetimin adını gör. Adı doğruysa **Tıkla** düğmesine bas. Hedef doğrulanamazsa veya pencere taşınırsa pencereyi yeniden seç.

Bulut sağlayıcısına soru ve varsa seçtiğin pencere görüntüsü yalnızca **paylaş ve gönder** ile iletilir. Önizlemede özel bilgi varsa göndermeden kapat. API ücreti doğabilir. Yerel sunucular için kullandığın modelin veriyi nasıl işlediğini kontrol et. Sohbet ve ekran rehberi yanıtları Mac komutu olarak çalıştırılmaz.

## DockDock Island

**Ayarlar → DockDock Island → Sistem göstergeleri** bölümünden AirPods ve ses çıkışı, devam eden indirmeler, varsayılan kamera ve mikrofon kullanımı veya boşta ağ hızını ayrı ayrı açabilirsin. Etkin ajan ve müzik görünümleri önceliklidir. Aygıt bilgisi tahminidir. Gizlilik kontrolü için macOS göstergelerine bak. İndirmeler için İndirilenler klasöründe güncellenen `.crdownload`, `.part` ve `.download` dosyaları kullanılır. Toplam boyut bilinmiyorsa aktarılan miktar görünür. Ekran kaydı sayacı DockDock’tan başlatılan yakalama işleminin seçim dahil süresini gösterir.

- **Görevler** · Etkin çalışma alanında ilgili ajan kartını aç. Codex, Antigravity ve isteğe bağlı Claude Code bağlantısının sunduğu başlıklar gösterilir. İki ajan çalışırken görevleri yan yana görünür. Ayrıntılar için ilgili tarafa tıkla. Otomatik geçiş açıksa aynı ajanın görevleri veya ikiden fazla ajanın gösterim sırası 15 saniyede bir değişir. Çentik boşken küçülür. Ekran paylaşmadan önce **Ayarlar → DockDock Island → Çentikte görev adlarını gizle** seçeneğini kullan.
- **Görev durumu** · Dönen halka ve hareketli çubuk çalışmanın sürdüğünü gösterir. Ajan adının yanındaki yüzde, 5 saatlik kullanım kotasından kalan paydır. Kota %15’in altına inince turuncuya döner. Son ölçüm 15 dakikadan eskiyse veya kota süresi dolduysa yüzde gizlenir. Yenilenme saatini görmek için imleci görevin üzerinde beklet. Çentik bildirimleri açıksa sonuç yaklaşık 6 saniye görünür. Yeşil **Bitti**, kırmızı **Hata**, turuncu **İptal edildi** anlamına gelir. Başlığa tıklayarak görevleri açabilirsin.
- **Müzik** · Müzik sekmesinden Music veya Spotify’ı bir kez seç. macOS isterse Otomasyon iznini onayla. Oynatıcı seçimi yeniden başlatmada hatırlanır. Parça duraklatıldığında satır kapanır. Bağlantıyı keserek seçimi kaldırabilirsin.
- **Kamera** · İmleç fiziksel kamera alanında görünmeyebilir. Çentik boşken kameranın hemen altındaki çizgiye tıkla. Görev veya müzik varsa görünen satırı seç. Menü çubuğundan **Çentiği aç** komutu da kullanılabilir.
- **Görünüm** · Canlı satırları **Ayarlar → DockDock Island** bölümünde kapatabilirsin. Liquid Glass için macOS 26 ve uyumlu SDK gerekir. Daha eski sürümlerde sistemin yarı saydam yüzeyi kullanılır.

| Çalışan görev | Tamamlanan görev |
| --- | --- |
| ![Çalışan Codex görevi](island-live-task.png) | ![Tamamlanan Codex görevi](island-finished.png) |

![İki ajanın görevleri ve kalan kotaları](island-split.png)

Çentiği açtıktan sonra iğneyle paneli sabitleyebilir, oklarla menü çubuğuna küçültebilirsin. Geri dönmek için DockDock menüsünden **Çentiğe geri getir** seçeneğini kullan. **Ayarlar → DockDock Island** bölümünde sekmelerin sırasını ve imleçle açılma davranışını değiştirebilirsin.

| Görevler | Odak |
| --- | --- |
| ![Görevler](island-tasks.png) | ![Odak](island-focus.png) |
| **Yapılacaklar** | **Notlar** |
| ![Yerel görevler](island-todo.png) | ![Notlar](island-notes.png) |

- **Takvim** bir aya göz atmanı, seçilen günü ya da gelecek yedi günü görmeni sağlar. Sonraki bir saat içinde başlayan toplantıların geri sayımı çentikte görünür. Tanınan HTTPS bağlantılarında Katıl düğmesi Google Meet, Zoom, Teams veya Webex adresini açar. Sağdaki Anımsatıcılar listesi açık işleri gösterir ve seçilen günden bağımsızdır.
- **Yapılacaklar** içinde yerel işler oluştur, grupla, sırala ve tamamla. Ayrı Anımsatıcılar görünümünde yapılan değişiklikler macOS’a yazılır.
- **Notlar** ve **Metinler** arama ve tek tıkla kopyalama sunar. Artı düğmesiyle eklenen kayıtlar ve yerel işler `~/Library/Application Support/DockDock/island-items.json` içinde düz metin olarak saklanır. Bu dosya ayar yedeğine girmez. Parola ve gizli anahtar saklamak için kullanma. Hızlı not, Dock’taki ortak notu açar. Apple Notlar eşitlemesi yoktur.
- **Odak** için 1 saniye ile 60 dakika arasında süre belirle. **Pomodoro** ile 1–90 dakikalık çalışma, 1–30 dakikalık mola ve 1–12 tur seç. Mola ve sonraki tur otomatik başlar. Atla düğmesi bir sonraki aşamaya geçer.
- **Müzik** alanında Music ve Spotify süre bilgisi verdiğinde ilerleme çubuğuyla parçada konum seçebilirsin. Görevler ve Raf, ana Dock’la aynı verileri kullanır.
- **Piyasa** bölümünde sembolü yazıp **İzle** düğmesine bas. Yahoo Finance’e seçili sembol ve dönem gönderilir. En fazla 12 sembol saklanır. Yalnızca seçili sembol yenilenir. Listeden çıkar komutuyla son sembolü kaldırınca istekler durur.

## Dosya rafı ve odak

- **Widget’lar → Dosya Rafı** ile seçili çalışma alanına bir raf ekle. Dosya ve klasörleri raf simgesine veya açık karta bırak. **Ekle** ile Finder’dan da seçebilirsin. Adıyla ara, tıklayarak aç veya büyüteçle Finder’da göster. Dosyayı başka bir uygulamaya sürükleyebilirsin.
- Raf yerel dosya yollarını saklar. Aynı öğeyi yeniden bıraktığında listenin başına gelir. Eksi düğmesi yalnızca raftaki kaydı kaldırır. Bir dosya taşınmışsa eski kaydı kaldırıp yeni konumdan yeniden ekle. Widget’ı kaldırıp eklediğinde listen korunur.
- **Odak** çalışırken DockDock’u kapatsan da bitiş zamanı korunur. Duraklatılan oturum aynı sürede kalır. Uygulama kapalıyken biten oturum sonraki açılışta sessizce tamamlanmış görünür.

## Görevler ve kullanım kotası

Codex ve Antigravity açıkken Dock’ta ayrı kartlarla görünür. Kartlar tüm çalışma alanlarında başlangıçta etkindir. **Widget’lar** bölümünden her alan için ayrı ayrı kapatabilir veya açabilirsin. Bir kartı sürükleyerek yerini değiştir. Uygulamadan çıktığında kart gizlenir, yeniden açtığında eski yerine döner.

- Kartta ilk aktif görev, görev sayısı ve kalan 5 saatlik kota görünür. Antigravity kartında öncelik Gemini kotasındadır. Tıklayarak etkin görevleri, model gruplarını, haftalık kotayı, varsa yenilenme zamanını ve son veri saatini gör. Yüzde görevin ilerlemesini göstermez.
- Görev başlıkları ekranda görünür. Ekran paylaşmadan önce istersen **Widget’lar** bölümünden ilgili kartları kapat. Uygulama kapandığında veya kartı kaldırdığında izleme durur.
- Codex kartı yerel görev kayıtlarından ve oturum günlüklerindeki son kota bildiriminden beslenir. Kayıt yeni değilse **Son veri** saatini dikkate al. Kota penceresi sona erdiğinde yeni bir ölçüm gelene kadar yüzde boş kalır.
- Antigravity görevleri yerel özetlerden gelir. Kota için [Google Antigravity CLI](https://antigravity.google/docs/getting-started/?app=antigravity&tab=cli) ve açık bir oturum gerekir. DockDock, Google imzalı `agy` aracını kendi Tools dizininde, `~/.local/bin`, `/opt/homebrew/bin` veya `/usr/local/bin` altında arar. [Kota sorgusu](https://antigravity.google/docs/cli/commands/usage/) Google hizmetine bağlanır ve CLI oturumunun kotalarını döndürür. Masaüstü ve CLI hesapları farklıysa değerler değişebilir.

### Görevler ve Claude Code

Codex, Antigravity ve Claude Code kartlarında izlenen bir görevin bitişi 90 saniye gösterilir. Bildirimler isteğe bağlıdır. Veri yoksa kota boş kalır. 15 dakikadan eski ölçümlerde uyarı gösterilir. İki saniyelik kontrollerin arasına sığan kısa görevler kaçabilir.

Claude Code için kartı ekle, **Ayarlar → Claude Code** bölümünü genişlet ve **Bağlantı dosyasını oluştur** düğmesine bas. Kalan kota için profili oluşturmadan önce durum satırını etkinleştir. Ardından proje klasöründe çalıştır.

```sh
claude --settings "$HOME/Library/Application Support/DockDock/ClaudeCode/dockdock.json"
```

Bu profil mevcut Claude ayar dosyalarını değiştirmez. İsteğe bağlı durum satırı seçili oturumun durum satırını değiştirir. Oturum veya klasör adı, durum, zaman ve varsa kota bilgisi aynı klasörde saklanır. DockDock istem metnini kaydetmez. Uygulamayı taşırsan profili yeniden oluştur. Bağlantıyı kullanmamak için Claude Code’u profil argümanı olmadan başlat. Entegrasyon [Claude Code olaylarını](https://code.claude.com/docs/en/hooks) ve [durum satırı verilerini](https://code.claude.com/docs/en/statusline) kullanır.

## Pencere önizlemeleri

**Ayarlar → Pencere önizlemeleri** bölümünde Dock simgeleri ve pencere değiştirici için ayrı ayrı **Kapalı**, **Sabit** veya **Canlı** seç. İlk kullanımda **Ekran kaydı izni iste** düğmesine bas ve macOS’ta DockDock’a izin ver. Sistem isterse uygulamayı yeniden aç.

- **İmleç bekleme süresi** için Hızlı, Normal veya Gecikmeli’yi seç. Hızlı ve Normal modlarda açık bir önizlemeden komşu simgeye geçtiğinde bekleme kısalır. İlk görüntünün ne zaman geleceği macOS’a da bağlıdır.
- **Dock simgeleri** için Canlı’yı seçip imleci çalışan bir uygulamanın simgesi üzerinde beklet. İlk kareler hazırlanırken imleci simge üzerinde tut. Uygulama adıyla önizleme tek kartta açılır. En fazla sekiz pencereyi yatay kaydırarak inceleyebilirsin.
- **Pencere değiştiricide** Liste, Kartlar ve Izgara düzenlerinde küçük resimler görünür. Sıkı, Simgeler ve Odaklı düzenlerinde üstte seçili pencerenin önizlemesi yer alır. Ok tuşlarıyla veya imleçle başka bir pencere seç. Ayarlar’daki **Pencere değiştiriciyi aç** düğmesiyle kısayol ayarlamadan deneyebilirsin.
- **Yeşil nokta** canlı görüntünün geldiğini belirtir. En fazla dört görünür kart saniyede 15 kareye kadar güncellenir. Seçilen karta öncelik verilir. Diğer görünür kartlar sabit kalır. Önizleme kapanınca yayın durur.
- DockDock sesi almaz, görüntüleri diske yazmaz ve ağ üzerinden paylaşmaz. Küçültülmüş pencereler ve diğer masaüstleri listeye alınmaz. Görüntü alınamazsa uygulama simgesi veya sabit küçük resim görünebilir.

## Kısayollar

**Ayarlar → Dock’ta klavyeyle gezin** seçeneğini aç. **⌃⌥D** ile listeyi açıp ok tuşlarıyla seçim yap. Return seçili öğeyi açar, Esc menüyü kapatır. Sabitlenen öğeler ve widget’lardan sonra çalışan diğer uygulamalar görünür. **+N** içindeki uygulamalar da tek tek listelenir. Çöp Sepeti ve DockDock ayarlarına listenin sonundan ulaşabilirsin.

Bir kısayolu başka bir uygulama kullanıyorsa çakışmayı giderdikten sonra **Yeniden dene** düğmesiyle kaydet. Kısayol kaydı sırasında Esc tuşuna basmak veya **Kısayolları özelleştir** bölümünü kapatmak kaydı iptal eder.

Pano geçmişi ilk açılışta kapalıdır. Açarsan bundan sonra kopyalanan en fazla 20 metin, HTTP(S) bağlantısı veya görsel yalnızca bellekte tutulur. Metin sınırı 32 KiB, PNG veya TIFF sınırı 3 MB. Gizli veya geçici olarak işaretlenen içerikler atlanır. Bu işaretler her uygulamada bulunmaz ve geçmiş hassas bilgiler içerebilir. Geçmişi kapatınca veya uygulamadan çıkınca saklanan öğeler silinir. **⌃⌥V** ile ara ve tekrar kopyalamak için bir öğeye tıkla.

Pencere değiştirici için **⌃⌥Tab** veya **⌥Tab** kısayolunu Ayarlar’dan açabilirsin. Açık masaüstündeki görünür pencereler listelenir. Sabit modda ilk 12 uygun pencere için küçük resim gösterilebilir. Belirli bir pencereyi öne getirmek için Erişilebilirlik gerekir. Bu izin yoksa uygulama öne gelir. Bu seçenekler varsayılan olarak kapalıdır.

## Görünüm

**Ayarlar → Çalışan uygulama işareti** bölümünde şekil ve renk seç. **Tema rengi** özgün rengi geri getirir. Yalnızca işaret ettiğin simgenin büyümesi için **Komşu simgeleri de büyüt** seçeneğini kapat.

![Çalışan uygulama işaretleri](gallery/indicators.png)

**Küçültme efekti** simgeye ikinci tıklamada çalışır. **Ölçek** ve **Huni** pencerenin çerçevesini simgeye doğru küçültür. Bu efektler görüntü kaydetmez. Hareketi Azalt açıksa ek animasyon gösterilmez. **macOS** varsayılan davranışı korur.

**Ayarlar → Widget ve önizleme açılışı** bölümünde animasyonların üzerine gelerek hareketi izle. Bir stile tıklayarak tüm alanlara uygula. Aşağıdaki örnekler DockDock’un saat ve takvim kartları ile kendi hareket eğrileri kullanılarak yavaşlatılmıştır.

| Bitişik | Sıvı | Yüzen kart |
| --- | --- | --- |
| ![Bitişik](open-joined.gif) | ![Sıvı](open-liquid.gif) | ![Yüzen kart](open-floating.gif) |

## Özel widget’lar

**Widget’lar → Yeni widget** ile seçili çalışma alanına bir kart ekle. Adını yaz, rengini ve türünü seç. Üst bölümdeki önizleme düzenleme sırasında güncellenir. Aynı türden birden fazla kart oluşturabilirsin.

| Tür | Neyi seçebilirsin? |
| --- | --- |
| Kısayol grubu | Uygulamalar, dosyalar, klasörler ve HTTP veya HTTPS adresleri. Bir öğeye tıklayarak aç. |
| Geri sayım | Hedef tarih ve saat. Kart, kalan süreyi ve hedefe ulaşıldığını gösterir. Alarm kurmaz. |
| Dünya saati | Şehre göre saat dilimi. Karta tıklayarak yerel tarihi de gör. |
| Sistem | CPU, RAM, pil, boş alan, indirme ve yükleme. İlk iki seçimin Dock’ta, tüm seçimlerin ayrıntı panelinde görünür. |
| Durum | Kendi betiğinden kısa bir mesaj, durum ve isteğe bağlı ilerleme yüzdesi gönder. |

**Widget’larım** bölümünde kartı tıklayarak Dock’a sabitle veya panelden kaldır. Üç nokta menüsünden düzenle, çoğalt ya da sil. Silme işlemi gruptaki dosyaları etkilemez. Tanımlar, yerel yollar ve web adresleri aynı çalışma alanının ayarlarında saklanır.

### Durum widget’ı

**Widget’lar → Yeni widget → Durum** ile kartı oluştur. **Komutu kopyala** düğmesi, kartın benzersiz kimliğini içeren bir Terminal komutu verir. Kartı kaydettikten sonra bu komutu betiğine ekleyebilirsin.

```sh
dockdock="/Applications/DockDock.app/Contents/MacOS/DockDock"
"$dockdock" --widget list
id="BURAYA_KART_KIMLIGINI_YAZ"
"$dockdock" --widget "$id" running "Testler çalışıyor" 65
"$dockdock" --widget "$id" success "Testler geçti" 100
"$dockdock" --widget "$id" error "Derleme başarısız"
"$dockdock" --widget "$id" idle "Sırada iş yok"
"$dockdock" --widget "$id" clear
```

Her satır ayrı bir örnektir. İlerleme 0 ile 100 arasında bir tam sayıdır. Tek satırlık metin en fazla 512 UTF-8 bayt olabilir. Durum kartı betik çalıştırmaz. Son mesajı ve zamanını yerel olarak `~/Library/Application Support/DockDock/WidgetStatus/` altında saklar. Bu veriler ayar yedeğine girmez. **Durumu temizle** ile son mesajı sil. Ekranda görünecek metne gizli bilgi koyma.

## 50 yerleşik widget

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
| Renk seçici | Ekrandan renk örnekleme ve HEX ya da RGB değerini kopyalama |
| Hızlı not | Bu Mac’te saklanan ortak not |
| CPU grafiği, sistem halkaları, ağ hızı | Son 30 işlemci örneği, işlemci ve bellek oranı, `en` ile başlayan ağ arayüzlerinde saniye başına aktarılan veri |
| Pano geçmişi | İsteğe bağlı arama, türe göre süzme ve tekrar kopyalama |
| Pencere değiştirici | Görünür uygulama pencereleri, sabit ve canlı önizlemeler |
| Asistan | Yazılı ve sesli komutlar, yapay zekâya soru ve ekran rehberi |
| GitHub | Açık deponun son Actions durumu, dört açık PR ve dört commit. Depoyu `sahip/depo` biçiminde gir. |
| Ekran yakala | Alan, pencere veya video seçimi. Masaüstüne kaydeder. Esc ile iptal et. |
| Bluetooth | Bağlı aygıtlar ve macOS’un bildirdiği pil yüzdeleri |
| Mikrofon | Giriş aygıtı seçimi ve donanım destekliyorsa sesi kapatma |
| Apple Kestirmeler | Mac’te kayıtlı kestirmeleri listele ve onaylayarak çalıştır. |
| Mail | Gelen kutusundaki okunmamış ileti sayısı ve en fazla beş gönderen ile konu |
| Hesap makinesi | Dört işlem |
| Çeviri | macOS 14.4 ve üstünde sistem çevirisi. Dil paketleri gerekebilir. |
| Bağlantı | Aynı adrese yapılan üç HTTPS isteğinin yanıt süreleri |
| Site durumu | Girilen sitenin HTTP durum kodu ve yanıt süresi |
| Terminal | `uptime`, `df -h /`, `sw_vers` veya `uname -m` çıktısı |
| Piyasa | Çentikle ortak sembol listesi ve grafik |
| Web kartı | Yerel HTML, CSS ve JavaScript düzenleyicisi. Yalnızca güvendiğin kodu kaydedip çalıştır. |
| Uygulama süresi | Bugün önde en çok kullanılan sekiz uygulamanın tahmini süresi |
| Ayna | Kameradan canlı önizleme. Kayıt yapmaz. |
| Git | Seçilen yerel depoda dal, son commit ve değişen dosyalar |
| Docker | Yerel Docker CLI ile konteyner durumlarını gösterir. Başlatma ve durdurma onay gerektirir. |
| Localhost | Kullanıcı hesabının TCP dinleyicileri. HTTP kullananları tarayıcıda açabilirsin. |
| AirPods | macOS’un bildirdiği kulaklık ve kutu pilleri |
| AirDrop | Karta dosya bırak ve alıcıyı sistem ekranından seç. |
| OCR | Bir ekran bölgesi seç, tanınan metni panoya kopyala. Geçici görüntü işlem sonunda silinir. |
| SSH | Kullanıcı, sunucu ve isteğe bağlı port kaydet. Bağlantıyı Terminal’de aç. Parola ekleme. |
| API Monitor | En fazla sekiz HTTPS adresinin HEAD durumunu ve gecikmesini ölç. İsteğe bağlı yenileme kart açıkken 30 saniyede bir çalışır. |

## Gizlilik ve izinler

Pencere önizlemeleri için Ekran Kaydı, tek tek pencereleri yönetmek için Erişilebilirlik izni gerekir. Takvim ve Anımsatıcılar erişimini ilgili araçlardan açabilirsin. Anımsatıcılar sekmesinde eklenen veya tamamlanan işler macOS’a kaydedilir.

Ekran rehberi için Ekran Kaydı, pencere yerleşimi, metin değiştirme, kaydırma ve düğmelere basmak için Erişilebilirlik gerekir. Kamerayı Ayna kartında açabilirsin. Mail, Otomasyon izni isteyebilir.

GitHub kontrolü depo adını GitHub’a gönderir. Site ve bağlantı kontrolleri yazdığın adrese HTTPS HEAD isteği yapar. Yeni sorgularda yalnızca sunucu adı ve depo adı yerel tercihlerde saklanır. Site kontrolü yönlendirmeyi izlemeden ilk HTTP kodunu gösterir. Bağlantı kartı üç ölçümün ortanca değerini Dock’ta gösterir. Adrese parola veya erişim anahtarı ekleme. Web kartındaki kod da yerel tercihlerde tutulur.

Uygulama süresi başlangıçta kapalıdır. Açıldığında DockDock çalışırken beş saniyede bir öndeki uygulamayı kontrol eder. İki dakikayı aşan hareketsizlikte süre eklemez. Adlar ve günlük toplamlar bu Mac’te kalır. Takibi kapatmak sayaçları temizler.

Ayarlar `~/Library/Application Support/DockDock/config.json` içinde yerel tutulur.
Dosya yolları ve web adresleri bu dosyada düz metindir. Kişisel ayar dosyanı hata raporlarına ekleme.
Hızlı not, Odak oturumu, su sayacı ve varsa seçilen şehir macOS kullanıcı tercihleri içinde saklanır. Notlar şifreli bir kasa değildir. Takvim, İndirilenler ve müzik erişimleri ilgili özelliği kullandığında macOS izni gerektirebilir.
Hava durumu özelliği bağlanmayı seçtiğinde girdiğin şehri ve o şehrin koordinatlarını [Open-Meteo](https://open-meteo.com/) hizmetine iletir. Cihazın konumunu almaz. Kart etkinken verileri yaklaşık 30 dakikada bir yeniler. Bağlantıyı kesmek için kartı açıp şehri unut. Veriler [Open-Meteo](https://open-meteo.com/en/docs) ve [GeoNames](https://www.geonames.org/) tarafından [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) ile sağlanır. Ücretsiz servis ticari olmayan kullanım içindir. Ticari bir dağıtım hazırlıyorsan [servis koşullarını](https://open-meteo.com/en/terms) incele.

Piyasa sekmesinde sembol eklersen seçili sembol ve dönem Yahoo Finance’e gönderilir. Fiyatlar gecikmeli olabilir. Son sembolü listeden çıkardığında sorgular durur.

**Ayarlar → Yedekle** çalışma alanlarını, ayarları ve sabitlenmiş öğelerin yollarını JSON dosyasına kaydeder. Yedek kişisel dosya yolları içerebilir. Dosya içerikleri ve yerel notlar yedeğe girmez.
