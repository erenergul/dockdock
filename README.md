<h1 align="center">DockDock</h1>

<p align="center">Mac’inde her ekran ve çalışma alanı için ayrı bir Dock oluştur.</p>

![Piksel temasında hareketli şehir manzarası ve DockDock](docs/dockdock-pixel.gif)

<p align="center">
  <a href="docs/english.md">English</a> ·
  <a href="#kurulum">Kurulum</a> ·
  <a href="docs/kullanim.md">Kullanım rehberi</a> ·
  <a href="https://github.com/erenergul/dockdock/archive/refs/heads/main.zip">Kaynak kodunu indir</a>
</p>

## Widget’lar

50 hazır widget arasından seçim yap. Bir odak oturumu başlat, farklı şehirlerde saati kontrol et veya Codex’te kalan kotanı gör.

<p align="center">
  <img src="docs/gallery/focus.png" width="32%" alt="25 dakikalık odak sayacı">
  <img src="docs/gallery/clock.png" width="32%" alt="İstanbul, Londra, New York ve Tokyo saatleri">
  <img src="docs/gallery/codex.png" width="32%" alt="Örnek Codex görevleri ve kalan kullanım kotası">
</p>

<p align="center">
  <img src="docs/gallery/water.png" width="32%" alt="Günlük su takibi">
  <img src="docs/gallery/countdown.png" width="32%" alt="Teslim tarihine geri sayım">
  <img src="docs/gallery/color.png" width="32%" alt="HEX renk seçici">
</p>

GitHub’da son derlemeyi ve açık PR’ları gör. Ekranın bir bölümünü kaydet, mikrofonu değiştir, Apple Kestirmeleri’ni çalıştır veya bir sitenin yanıt süresini ölç.

**Geliştirme araçları** ile yerel Git değişikliklerini, Docker konteynerlerini ve dinleyen bağlantı noktalarını gör. SSH hedeflerini kaydet ve API yanıt sürelerini ölç. AirDrop kartına dosya bırak, OCR ile ekrandan metin kopyala veya AirPods pilini kontrol et.

**Kendi widget’ını oluştur.** Proje dosyalarını ve bağlantılarını tek kartta topla, teslim tarihine geri sayım ekle veya CPU ve bellek kullanımını aynı kartta izle. [Durum widget’ı](docs/kullanim.md#durum-widgetı) ile kendi betiğinden ilerleme yüzdesi ve sonuç gönder.

<details>
<summary>Örnek bir derlemeyi Dock’ta izle</summary>

| Çalışıyor | Tamamlandı |
| :---: | :---: |
| ![Derleme sürüyor](docs/gallery/status.png) | ![Derleme tamamlandı](docs/gallery/status-done.png) |

</details>

[Tüm widget’lar](docs/kullanim.md#50-yerleşik-widget) · [Özel widget oluşturma](docs/kullanim.md#özel-widgetlar)

## Asistan

**⌥ Option’a iki kez bas**, çentikte “Dinliyorum” yazınca “25 dakika odak başlat” de. Ses dalgası ve tanınan metin konuşurken görünür. Durakladığında Doki komutu işler ve sonucu çentikte gösterir.

<p align="center">
  <img src="docs/gallery/doki.png" width="536" alt="Çentikte Doki’nin dinleme göstergesi, ses dalgası ve canlı komut metni">
</p>

**Ayarlar → Doki** bölümünden sesli yanıtları ve “Hey Doki” ile uyandırmayı açabilirsin. İkisi de başlangıçta kapalıdır. “Hey Doki” açıkken mikrofon arka planda çalışır. Turuncu mikrofon simgesi beklediğini gösterir. Konuşma Mac’te tanınır.

**Kişisel komutlar** ile “Çalışmaya başlayalım” dediğinde Safari ve Codex’i açıp odak oturumu başlatan bir akış oluştur. Ses, hız ve model seçimini Doki ayarlarında yap. “Ekranıma bak” diye başlayan sorularda Doki pencereyi paylaşmadan önce onay ister.

Menü çubuğunda **DockDock → Asistan…** ile aç. “25 dakika odak başlat” veya “Safari ve Codex’i yan yana aç” yaz. Mikrofonla da söyleyebilirsin. Komutu gözden geçirip gönder.

<p align="center">
  <img src="docs/gallery/assistant.png" width="500" alt="Odak ve Codex kotası için iki adımlı planın onay ekranı">
</p>

“Kod alanına geç, ardından 25 dakika odak başlat” gibi istekleri tek seferde yaz. **Onayla ve çalıştır** ile adımları sırayla başlat. Uyumlu Mac’lerde **Apple ile planla** doğal dille yazdığın isteği cihazda bir adım listesine dönüştürür.

**Ekran rehberi** için bir pencere seç ve aradığın düğmeyi sor. Asistan hedefi işaretleyebilir. Bir düğmeye basmadan önce adını görüp onay verirsin. [Komutlar ve model seçimi](docs/kullanim.md#asistan)

## Temalar

**Tema galerisi** altı hazır tasarımla gelir. Özel yüzeyler oluşturabilir, JSON olarak paylaşabilir ve topluluk temalarını yenileyebilirsin.

Her çalışma alanına ayrı bir tema ve simge paketi seç. 25 temanın 13’ünde hareketli sahneler var.

**Tema atölyesi** ile iki renk, köşe yuvarlaklığı, gölge ve şeffaflık seç. Görünümünü JSON dosyası olarak paylaş.

| Neon Yağmur | Derin Uzay |
| :---: | :---: |
| ![Neon Yağmur](docs/gallery/neonRain.png) | ![Derin Uzay](docs/gallery/deepSpace.png) |
| **Orman** | **Okyanus** |
| ![Orman](docs/gallery/forest.png) | ![Okyanus](docs/gallery/ocean.png) |

Lo-Fi Oda, Duru Cam, Holografik, Retro Mac ve Tek Renk seçeneklerini de deneyebilirsin. **Dinamik** tema, günün saatine ve masaüstü resminin rengine uyum sağlar.

**Liquid Glass** temasında Dock ve açılan panellerin şeffaflığını ayarla. Simgeler ve yazılar net kalır.

<details>
<summary>Şeffaflık ayarını göster</summary>

![Liquid Glass temasında yüzde 68 şeffaflık](docs/gallery/liquid-glass.png)

</details>

| Kutup Işıkları | Sakura |
| :---: | :---: |
| ![Kutup Işıkları](docs/gallery/aurora.jpg) | ![Sakura](docs/gallery/blossom.jpg) |
| **Plak** | **Tutulma** |
| ![Plak](docs/gallery/studio.jpg) | ![Tutulma](docs/gallery/eclipse.jpg) |

<details>
<summary>Yosun, Köz ve sekiz tema daha</summary>

| Yosun | Köz |
| :---: | :---: |
| ![Yosun](docs/gallery/kelp.jpg) | ![Köz](docs/gallery/cinder.jpg) |
| **Piksel** | **Zirve** |
| ![Piksel](docs/gallery/pixel.jpg) | ![Zirve](docs/gallery/alpine.jpg) |
| **Cam** | **Gece** |
| ![Cam](docs/gallery/glass.jpg) | ![Gece](docs/gallery/black.jpg) |
| **Lagün** | **Mercan** |
| ![Lagün](docs/gallery/lagoon.jpg) | ![Mercan](docs/gallery/coral.jpg) |
| **Alacakaranlık** | **Kırağı** |
| ![Alacakaranlık](docs/gallery/dusk.jpg) | ![Kırağı](docs/gallery/frost.jpg) |

</details>

## Canlı çentik

Codex, Antigravity ve Claude Code görevlerini takip et. Dönen halka çalışmanın sürdüğünü, yüzde ise kalan kullanım kotasını gösterir. Göreve tıklayarak ayrıntıları, parçaya tıklayarak müzik kontrollerini aç.

İki ajan aynı anda çalışırken görevleri yan yana görünür. Her birinin kendi rengi, kotası ve hareketli çubuğu vardır. Ayrıntılar için ilgili tarafa tıkla.

![Codex ve Antigravity görevleri yan yana](docs/island-split.png)

| Görev ve müzik | Takvim ve anımsatıcılar |
| :---: | :---: |
| ![Çalışan Codex görevi ve çalan parça](docs/island-live.png) | ![Çentikte aylık takvim ve anımsatıcılar](docs/island-calendar.png) |

Çentiksiz ekranlarda aynı araçlara menü çubuğundan ulaş. [Çentik ayarları](docs/kullanim.md#dockdock-island) · [Ajan bağlantıları](docs/kullanim.md#görevler-ve-kullanım-kotası)

## Dock’u kullanırken

- **Çalışma alanları** — Uygulama, klasör ve bağlantıları sabitle. ⌃⌥W ile günlük kullanım, iş ve kod düzenleri arasında geçiş yap.
- **Canlı pencere önizlemeleri** — Bir uygulamanın üzerinde bekleyip açık pencerelerini izle. Pencereleri yan yana yerleştir veya ekrana sığdır.
- **Müzik** — Apple Music ve Spotify’da parçayı değiştir, duraklat veya istediğin bölüme geç.
- **Simgeler** — Çalışan uygulamaların işaretini ve rengini seç. Büyütmeyi yalnızca imlecin altındaki simgeyle sınırla.
- **Kart açılışları** — Widget’ların ve pencere önizlemelerinin nasıl açılacağını seç.

| Bitişik | Sıvı | Yüzen kart |
| :---: | :---: | :---: |
| ![Bitişik kart açılışı](docs/open-joined.gif) | ![Sıvı kart açılışı](docs/open-liquid.gif) | ![Yüzen kart açılışı](docs/open-floating.gif) |

## Kurulum

Menü çubuğundaki **Kurulum rehberi** ile Dock konumunu, kart stilini ve kullanacağın özelliklerin izinlerini seç.

DD simgesinin altındaki çizgiye tıklayarak masaüstünü göster. Tekrar tıkladığında pencerelerin geri gelir. Sabit simgeleri, açık uygulamaları ve widget’ları doğrudan Dock’ta veya **DD → Simgeleri sırala…** menüsünde birlikte sıralayabilirsin.

İki Dock üst üste geliyorsa **Ayarlar → macOS Dock’unu gizle** seçeneğini aç. DockDock, imleci ekran kenarına götürdüğünde sistem Dock’unun açılmasını bir saat geciktirir. Çıkınca önceki ayarların geri gelir.

DockDock, SwiftUI ve AppKit ile geliştirilen açık kaynaklı bir macOS uygulamasıdır. Kaynaktan derlemek için macOS 14 veya üzeri ve Xcode 16 veya üzeri gerekir.

```sh
git clone https://github.com/erenergul/dockdock.git
cd dockdock
Scripts/build.sh
open dist/DockDock.app
```

[İzinler ve gizlilik](docs/kullanim.md#gizlilik-ve-izinler) · [Katkıda bulun](CONTRIBUTING.md) · [Hata bildir](https://github.com/erenergul/dockdock/issues/new/choose) · [GPL-3.0-only](LICENSE)
