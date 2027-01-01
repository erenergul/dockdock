# DockDock · 1.0 öncesi durum

Güncel geliştirme sürümü 0.9.7. Önceki planda 0.9.3 ile 0.9.9 arasına dağıtılan geliştirmeler 0.9.3’te birleştirildi. [Kullanım rehberi](../README.md) ile [ölçüm ve test notları](inceleme.md) ayrı tutulur.

## 0.9.3 kapsamı

| Alan | Kullanıma hazır | Doğrulamanın sınırı |
| --- | --- | --- |
| Güncelleme | Konum, sürüm, izinler, kopya uyarısı ve JSON yedeği | Önceki kullanıcı ayarlarıyla geçiş, imza eşleşmesi ve bozuk dosya testi yapıldı. |
| Klasör ve pencere | Arama, alt klasörler, sürükleme, Finder ve pencere yerleşimi | Geometri, aynı başlıklı pencereler ve erişilemeyen klasör test edildi. |
| Yapay zekâ kartları | Claude Code profili, görev sonu işareti, isteğe bağlı bildirim ve eski kota uyarısı | Claude Code için örnek olaylar kullanıldı. Görev sonu başarı garantisi vermez. |
| Klavye | Tuş atama, çakışma uyarısı, gezinme menüsü ve erişilebilirlik etiketleri | Carbon olayları uygulama içinde sınandı. |
| Ekranlar | Her ekranda panel ve ikincil ekran başına düzen | Tek fiziksel ekranla çalışıldı. İkinci ekran için kimlik, durum eşitleme ve yeniden bağlanma model testleri var. |
| Günlük araçlar | Anımsatıcılar, ses çıkışı, üç oynatıcıyla ses kontrolü ve yerel LRC | Ses çıkışı salt okunur doğrulandı. Kullanıcı kayıtları ve ses düzeyi değiştirilmedi. |
| Görünüm | 14 tema, sekiz hareketli sahne, Grafit simgeler, kalıcı kedi ve köpek gelişimi ve üç dil | 26 yerleşik kart açıldı. Dört özel widget türü ayrıca mevcut. |
| Dağıtım | Evrensel yerel derleme, kaynak ZIP’i, CI, katkı rehberi ve hata şablonu | Otomatik iş akışı depoda hazır. Uzak hizmette çalıştırılmadı. |

## 1.0 kararından önce açık kontroller

- [x] Apple Silicon üzerinde 0.9.2 → 0.9.3 güncellemesi. Aynı uygulama kimliğini ve kayıtlı tek kopyayı doğrula, ekran kaydı iznini koru.
- [x] Dört test penceresiyle canlı yayınları başlat, renk değişimini izle, kapat ve görüntülerin temizlendiğini doğrula.
- [ ] Farklı bir macOS hesabında temiz kurulum, izin reddi ve izin verme, ardından gerçek geri dönüş denemesi yap. Mevcut kullanıcı hesabının izinlerini sıfırlama.
- [ ] Intel Mac, fiziksel ikinci ekran, farklı ölçek, uyku ve tam ekran geçişleriyle dene. Gerçek klavye ve VoiceOver ile tüm menü yolunu dolaş.
- [ ] Finder sürüklemelerini, çıkarılabilir diski, pencere komutlarını, anımsatıcı ekleme ve tamamlamayı deneme verileriyle kontrol et. Ses aygıtı değişimini ve üç oynatıcıyı dene.
- [ ] Claude Code kurulu bir ortamda profil, kota sunan oturum, görev sonu ve macOS bildirimlerini doğrula.
- [ ] Uzun oturumda güç tüketimini ve bellek kullanımını ölç. Kaynak paketini herkese açmadan önce katkı ve hata bildirim akışını çalıştır. Doğrudan uygulama dağıtılacaksa Developer ID ve Apple noter sürecini ayrıca tamamla.

## 0.9.4 · DockDock Island

- [x] Kamera çevresinde görev sayısı ve sayaç, çentiksiz ekran için menü çubuğu üzerinden erişim.
- [x] Görev ve kota ayrıntıları, görev adlarını gizleme, odak ve görev bitişi için kısa bildirim.
- [x] Odak denetimleri, Music ve Spotify bağlantısı, çalışma alanının dosya rafı.
- [x] Uygulamanın test panelinde tıklama, sekme geçişi, duraklatma, raf işleyicisi, otomatik kapanma ve devre dışı bırakma.
- [ ] Fiziksel çentiksiz ekran, Finder’dan sürükleme ve gerçek oynatıcı oturumlarıyla doğrulama.

## 0.9.5 · Çentik araçları

- [x] Sabitleme, menüye küçültme, geri yükleme, sekme sırası ve dönüşümlü göstergeler.
- [x] Takvim, toplantı bağlantıları, Anımsatıcılar, yerel listeler, notlar ve kayıtlı metinler.
- [x] Saniye ayarı, Pomodoro aşamaları, atlama, kaldığı yerden sürdürme ve müzikte konum seçme.
- [x] İsteğe bağlı skor ve piyasa sekmeleri. Servis yanıtı örnekleri üzerinden veri okuma sınandı.
- [ ] Canlı maçta skor değişimi, gerçek takvimden toplantıya katılma, Music ve Spotify’da konum seçimi ve fiziksel çentiksiz ekranı doğrula.

## 0.9.6 · Çentik etkileşimi

- [x] Sabit sekme konumları, etkin araç başlığı ve belirgin kalan kota.
- [x] Üst kenara sabit açılma, iki yanda imleç algılama, bildirim sırasında yeniden açma.
- [x] Uygulama içi testte on ayrı sekmeye tıklama, menüye küçültme ve geri dönme.
- [ ] Farklı kamera ölçülerinde ve gerçek çentiksiz ekranda hareketi gözle kontrol et.

## 0.9.7 · Canlı satırlar

- [x] Çalışan görev ve çalan parça için otomatik genişleme, iki satırın birlikte gösterimi ve tıklanabilir alt tutamaç.
- [x] Görev gizliliği, çoklu görev geçişi ve oynatıcı seçiminin korunması.
- [ ] Music ve Spotify ile gerçek parça değişimlerini, haricî çentiksiz ekranı ve farklı kamera ölçülerini fiziksel cihazlarda doğrula.

Yapay zekâ komut kutusu sonraki sürümlere ertelendi.
