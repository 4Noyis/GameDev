# Commander Auto Battler

Kart tabanlı auto battler, deck builder, light roguelike. Tek oyunculu. Oyuncu sahada olmayan bir Commander'ı oynar ve kartlarla sınırlı sayıda birimden ordu kurar.

- GDD (tasarımın tek kaynağı): https://claude.ai/artifact/L5xKb9rn8tBPimkhhEL4v1 (Claude Doc, Türkçe). Kural değişikliği önce GDD'ye yazılır.
- Kullanıcıyla Türkçe konuş. Kod, dosya adları ve commit mesajları İngilizce.

## Yapı

- `game/`: Godot 4 projesi (GDScript, Forward+ renderer).
  - `scenes/`, `scripts/core|battle|ui/`, `data/cards|commanders/` (kart ve komutan verisi `.tres` Resource olarak), `art/` (sprite, Aseprite kaynakları, ortamlar), `audio/`, `addons/`.
  - Kod: `scripts/core/` saf kurallar (`FightState`, `BattleSim`, `AutoPlayer`, veri sınıfları), `scripts/battle/` 3D sahne (`Arena`, `UnitView`, `fight_main.gd`), `scripts/ui/` arayüz (`FightUI`). Giriş sahnesi `scenes/main.tscn`.
- `prototype/index.html`: tarayıcıdaki tek fight prototipi (HTML/JS). Kural ve denge referansı olarak kullanılır, oyun kodu değildir.

## Görsel stil

Grimdark gotik fantezi, Diablo 2 (2000) tarzı bir his: yalancı-izometrik ortografik kamera (45° yaw, 30° pitch), düşük ambient, ateş kaynaklı yüksek kontrastlı karamsar ışık, sis ve vinyet. Karakterler önceden render edilmiş 2D sprite'lar olacak (3D modelden 8 yönlü render, `AnimatedSprite3D` ile 3D sahnede); pixel art değil. Şu anki 18 px palet sprite'ları (`PixelArt`) sadece yer tutucu. Kendi oyunumuzun karakter ve varlıklarını kullanırız, Diablo 2'nin varlıkları/karakterleri kopyalanmaz.

## Çalıştırma

- Oyun: `/Applications/Godot.app/Contents/MacOS/Godot --path game` (bot oynasın: `-- --autoplay`).
- Testler: `Godot --headless --path game -s res://tests/test_core.gd` (önce bir kez `--headless --path game --import`). Her zaman `timeout` ile çalıştır: script hatasında Godot kapanmaz.
- Ekran görüntüsü: `Godot --path game --write-movie /tmp/x/f.png --fixed-fps 10 --quit-after 200 -- --autoplay` (pencere arka plandayken normal çalıştırmada macOS render'ı durdurur).

## Git akışı

- Depo: https://github.com/4Noyis/GameDev (public). `main` her zaman çalışır durumda kalır, doğrudan main'e commit atılmaz.
- Her değişiklik ayrı bir branch'te yapılır; yanlış giden bir iş branch silinerek geri alınır.
- Claude'un açtığı her branch'in adı `GünAySaatDakika-claude` ile biter, zaman yerel saatle `date +%d%m%H%M` çıktısıdır. Örnek: `feature/battle-sim-19122147-claude`.
- Branch push'lanır, main'e birleştirme kullanıcının onayıyla yapılır.

## Kurallar

- Oyun mantığı (dövüş simülasyonu, ekonomi, kart birleşme) görselden ayrı, saf GDScript sınıflarında olsun ki headless test edilebilsin.
- Denge sayıları koda gömülmez, `data/` altındaki Resource dosyalarında durur.
- Headless çalıştırma: `/Applications/Godot.app/Contents/MacOS/Godot --headless --path game ...`
- Büyük ikili dosyalar (png, aseprite, blend, ses) Git LFS ile takip edilir (`.gitattributes`).
- İş takibi `bd` (beads) ile: `bd ready`, `bd create`, `bd close`.
