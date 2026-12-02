# ❄︎ Lapa

**Mac'inin masaüstüne kış geliyor.** Kar pencerelerin, widget'ların ve Dock'un üstünde birikiyor. Köşede ışıkları yanan bir çam ağacı ve minderinde uyuyan bir kedi var. Noel Baba arada bir kızağıyla geçip hediye bırakıyor.

*A little winter for your Mac: snow settles on your windows, widgets and Dock, a cosy tree and a sleeping cat live in the corner, and Santa drops by with presents. (Turkish & English below.)*

<p align="center"><img src="docs/icon.png" width="160" alt="Lapa"></p>

## 🎁 İndir

**[Lapa'yı indir (DMG)](../../releases/latest)**: DMG'yi aç, **Lapa**'yı **Applications** klasörüne sürükle, oradan aç.

macOS 14 ve üstü, Apple Silicon ve Intel Mac'lerde çalışır.

### İlk açılışta
Lapa ücretli bir Apple geliştirici hesabıyla imzalanmadığı için macOS ilk açılışta uygulamayı durdurabilir:

1. Uyarıda **Bitti**'ye tıkla.
2. **Sistem Ayarları → Gizlilik ve Güvenlik**'e git, aşağı kaydır, Lapa'nın yanındaki **Yine de Aç**'a tıkla.

Bunu sadece bir kez yapman yeterli. Lapa internete bağlanmaz, bütün kodu bu sayfada.

## ✨ Neler yapabilirsin

Lapa menü çubuğunda bir **❄︎** olarak durur. Her şey o menüde.

| | |
|---|---|
| **Kar** | Yağar; pencerelerin, widget'ların ve Dock'un üstünde birikir. Yuvarlak köşelerden süzülür. *Hafif kar / Lapa lapa / Tipi* |
| **Pencereyi salla** | Üstündeki kar dökülür. Pencereyi kapatınca da aşağı düşer. |
| **Rüzgâr** | Rüzgâr kartındaki oku sürükle: kar o yöne savrulur, pencerelerin rüzgâr alan kenarında birikip oradan dökülür. |
| **Kar topu** | Fareyi tıklamadan karlı bir yüzeyin üstünde yavaşça yana gezdir: kar topu yuvarlanıp büyür. Basılı tutup taşı, bırak düşsün. |
| **Kardan adam** | Üç topu üst üste koy: bere, atkı, havuç burun gelir. |
| **Kedi** | Fareyi üstüne getir, uyanıp sana bakar. Bir süre bilgisayara dokunmazsan ağaca gidip bir süsü yere düşürür. 🐈‍⬛ |
| **Noel Baba** | Her 10 dakikada bir kızağıyla geçer, karı süpürür ve bir hediye bırakır. Hediyeye tıkla: içinden çıkan süs uçup ağaca asılır ve orada kalır. |
| **Touch Bar** | Ekranın altından çıkan kar Touch Bar'a düşer. Parmağınla dokununca savrulur. |
| **Duvar kağıdı** | *Kış duvar kağıdını kur* ile akşam dağ manzarası; *Eski duvar kağıdıma dön* ile geri alırsın. |

### Kısayollar
Her yerde çalışır, menüyü açmana gerek yok.

| Kısayol | |
|---|---|
| ⌃⌥K | Kızağı çağır |
| ⌃⌥J | Kedi yaramazlık yapsın |
| ⌃⌥M | Kardan adam yap |
| ⌃⌥R | Rüzgâr kartı |
| ⌃⌥C | Karı temizle |

## 🔒 Gizlilik
Lapa yalnızca açık pencerelerin **ekrandaki konumunu ve boyutunu** okur (karın nereye konacağını bilmek için). Pencerelerin içeriğine bakmaz, ekran kaydı almaz, internete bağlanmaz. Ayarların ve topladığın süsler sadece senin Mac'inde durur.

Touch Bar'da her zaman görünmek için Touch Bar uygulamalarının kullandığı resmi olmayan bir macOS yöntemini kullanır.

## 🗑 Kaldırmak
❄︎ → *Eski duvar kağıdıma dön*, sonra ❄︎ → *Çıkış* ve Lapa'yı Applications'tan çöpe at.

## 🛠 Kendin derle
Xcode 16 ve üstü gerekir.

```sh
swift build -c release && .build/release/Lapa   # çalıştır
scripts/make-release.sh 1.0                     # Lapa.app ve DMG → dist/
```

## English
Lapa is a cosy winter scene for macOS 14+: snow that piles up on windows, widgets and the Dock (and drapes over their rounded corners), adjustable wind, snowballs and snowmen you build with your pointer, a decorated tree with a sleeping cat who occasionally knocks an ornament off, and Santa's sleigh that sweeps the snow and drops presents whose ornaments you collect on the tree. Snow even falls onto the Touch Bar. It reads only window positions, never contents, and never goes online. Download the DMG from Releases; on first launch use **System Settings → Privacy & Security → Open Anyway**.

## Teşekkürler
Pencerelere kar biriktirme fikri [Snowy](https://github.com/soloiaros/snowy-mac) ve kar topu/kardan adam fikri [WinterIsComing](https://github.com/yike-shi/WINTER_IS_COMING) uygulamalarından ilham aldı. Lapa'nın kodu ve çizimleri sıfırdan yazıldı.

## Lisans
MIT — bkz. [LICENSE](LICENSE).
