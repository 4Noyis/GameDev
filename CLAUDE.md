# Commander Auto Battler

Kart tabanlı auto battler, deck builder, light roguelike. Tek oyunculu. Oyuncu sahada olmayan bir Commander'ı oynar ve kartlarla sınırlı sayıda birimden ordu kurar.

- GDD (tasarımın tek kaynağı): https://claude.ai/artifact/L5xKb9rn8tBPimkhhEL4v1 (Claude Doc, Türkçe). Kural değişikliği önce GDD'ye yazılır.
- Kullanıcıyla Türkçe konuş. Kod, dosya adları ve commit mesajları İngilizce.

## Yapı

- `game/`: Godot 4 projesi (GDScript, Forward+ renderer).
  - `scenes/`, `scripts/core|battle|ui/`, `data/cards|commanders/` (kart ve komutan verisi `.tres` Resource olarak), `art/` (sprite, Aseprite kaynakları, ortamlar), `audio/`, `addons/`.
- `prototype/index.html`: tarayıcıdaki tek fight prototipi (HTML/JS). Kural ve denge referansı olarak kullanılır, oyun kodu değildir.

## Görsel stil

HD-2D: 3D ortamda pixel art karakterler (Octopath Traveler benzeri). Karakterler `Sprite3D` / `AnimatedSprite3D` ile billboard, ortam 3D mesh. Pixel art için texture filtresi nearest (proje varsayılanı). Kaynak sprite'lar Aseprite'ta (`art/aseprite/`), dışa aktarılan PNG'ler `art/sprites/`.

## Kurallar

- Oyun mantığı (dövüş simülasyonu, ekonomi, kart birleşme) görselden ayrı, saf GDScript sınıflarında olsun ki headless test edilebilsin.
- Denge sayıları koda gömülmez, `data/` altındaki Resource dosyalarında durur.
- Headless çalıştırma: `/Applications/Godot.app/Contents/MacOS/Godot --headless --path game ...`
- Büyük ikili dosyalar (png, aseprite, blend, ses) Git LFS ile takip edilir (`.gitattributes`).
- İş takibi `bd` (beads) ile: `bd ready`, `bd create`, `bd close`.
