# DockDock

Mac’inde iş, kod ve günlük kullanım için ayrı Dock düzenleri oluştur. Her ekranda farklı uygulamalar, klasörler ve widget’lar kullan. macOS’un kendi Dock ayarları değişmez.

![Piksel temasında DockDock](docs/dockdock-pixel.gif)

[English](docs/english.md) · [Kullanım rehberi](docs/kullanim.md) · [Kaynak kodunu indir](https://github.com/erenergul/dockdock/archive/refs/heads/main.zip)

## Özellikler

- **Çalışma alanları** — Uygulama, dosya ve bağlantıları sabitle. ⌃⌥W ile düzenler arasında geçiş yap.
- **Canlı çentik** — Görev adını, çalışma durumunu ve çalan parçayı tıklamadan gör. İş bittiğinde çentik sonucu gösterir. Çentiksiz ekranlarda aynı araçlara menü çubuğundan ulaş.
- **Pencere önizlemeleri** — Uygulama simgesinin üzerinde bekleyerek açık pencereleri izle. Pencereleri yan yana yerleştir veya ekrana sığdır.
- **Görev takibi** — Codex, Antigravity ve Claude Code için etkin görevleri ve varsa kalan kullanım kotasını takip et.
- **Müzik** — Apple Music ve Spotify’da parçayı değiştir, duraklat veya istediğin bölüme geç.
- **Günlük araçlar** — Takvim, anımsatıcılar, Pomodoro, notlar, dosya rafı ve pano geçmişini Dock’tan aç.
- **Widget’lar** — 26 hazır widget arasından seçim yap. Kendi kısayol grubunu, geri sayımını, dünya saatini veya sistem göstergeni oluştur.
- **Görünüm** — 14 tema, özel simgeler ve üç farklı kart açılış stili arasından seçim yap.

| Canlı çentik | Takvim |
| --- | --- |
| ![Görev ve çalan parça](docs/island-live.png) | ![Çentikte takvim ve anımsatıcılar](docs/island-calendar.png) |

## Kurulum

macOS 14 veya üzeri ve Xcode 16 veya üzeri gerekir.

```sh
git clone https://github.com/erenergul/dockdock.git
cd dockdock
Scripts/build.sh
open dist/DockDock.app
```

[İzinler ve gizlilik](docs/kullanim.md#gizlilik-ve-izinler) · [Katkıda bulun](CONTRIBUTING.md) · [Hata bildir](https://github.com/erenergul/dockdock/issues/new/choose) · [GPL-3.0-only](LICENSE)
