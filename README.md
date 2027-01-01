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

26 hazır widget arasından seçim yap. Bir odak oturumu başlat, farklı şehirlerde saati kontrol et veya Codex’te kalan kotanı gör.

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

**Kendi widget’ını oluştur.** Proje dosyalarını ve bağlantılarını tek kartta topla, teslim tarihine geri sayım ekle veya CPU ve bellek kullanımını aynı kartta izle. [Durum widget’ı](docs/kullanim.md#durum-widgetı) ile kendi betiğinden ilerleme yüzdesi ve sonuç gönder.

<details>
<summary>Örnek bir derlemeyi Dock’ta izle</summary>

| Çalışıyor | Tamamlandı |
| :---: | :---: |
| ![Derleme sürüyor](docs/gallery/status.png) | ![Derleme tamamlandı](docs/gallery/status-done.png) |

</details>

[Tüm widget’lar](docs/kullanim.md#26-yerleşik-widget) · [Özel widget oluşturma](docs/kullanim.md#özel-widgetlar)

## Temalar

Her çalışma alanına ayrı bir tema ve simge paketi seç. 15 temanın sekizinde hareketli sahneler var.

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
<summary>Diğer 10 temayı göster</summary>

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

DockDock, SwiftUI ve AppKit ile geliştirilen açık kaynaklı bir macOS uygulamasıdır. macOS’un kendi Dock ayarlarını değiştirmez. Kaynaktan derlemek için macOS 14 veya üzeri ve Xcode 16 veya üzeri gerekir.

```sh
git clone https://github.com/erenergul/dockdock.git
cd dockdock
Scripts/build.sh
open dist/DockDock.app
```

[İzinler ve gizlilik](docs/kullanim.md#gizlilik-ve-izinler) · [Katkıda bulun](CONTRIBUTING.md) · [Hata bildir](https://github.com/erenergul/dockdock/issues/new/choose) · [GPL-3.0-only](LICENSE)
