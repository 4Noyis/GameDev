class_name PixelArt
extends RefCounted
## Placeholder pixel art built from palettes, same as the browser prototype.
## Real sprites from Aseprite replace these later (art/sprites/).

const BODY := ["....hhhh....", "...hhhhhh...", "...hssssh...", "...sesses...", "...ssssss...", "....ssss....",
	"..aaaccaaa..", ".saaaccaaas.", ".saaaaaaaas.", ".s.bbbbbb.s.", "...aaaaaa...", "...ll..ll...",
	"...ll..ll...", "...ll..ll...", "...kk..kk...", "..kkk..kkk.."]
const ROBE_LEGS := ["...aaaaaa...", "...aaaaaa...", "..aaaaaaaa..", "..aaaaaaaa..", "..abaaaaba..", "..kkk..kkk.."]


static func _px(img: Image, x: int, y: int, col) -> void:
	if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
		return
	img.set_pixel(x, y, Color(col) if col is String else col)


static func unit_image(p: Dictionary) -> Image:
	var img := Image.create(18, 18, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rows: Array = BODY.slice(0, 10) + ROBE_LEGS if p.get("robe", false) else BODY
	for j in rows.size():
		var row: String = rows[j]
		for i in row.length():
			var ch := row[i]
			if ch != ".":
				_px(img, i + 3, j + 2, p.get(ch, p.get("a", "#888888")))
	if p.get("beard", false):
		for xy in [[6, 7], [7, 7], [8, 7], [9, 7], [10, 7], [11, 7], [7, 8], [8, 8], [9, 8], [10, 8], [8, 9], [9, 9]]:
			_px(img, xy[0], xy[1], p.h)
	if p.get("ears", false):
		_px(img, 5, 5, p.s)
		_px(img, 12, 5, p.s)
	match p.get("w", "none"):
		"sword":
			for y in range(2, 11):
				_px(img, 15, y, "#e6ecf2")
			for y in range(3, 10):
				_px(img, 16, y, "#aab4c0")
			for x in range(14, 17):
				_px(img, x, 11, "#c9a35a")
			_px(img, 15, 12, "#5a3a22")
		"axe":
			for y in range(3, 15):
				_px(img, 15, y, "#6b4a2a")
			for y in range(3, 8):
				_px(img, 16, y, "#b9c2cc")
				_px(img, 17, y, "#8f99a4")
			_px(img, 14, 4, "#8a949e")
			_px(img, 14, 5, "#8a949e")
		"shield":
			for x in range(13, 17):
				for y in range(8, 14):
					var rim := x == 13 or x == 16 or y == 8 or y == 13
					_px(img, x, y, "#c9ced6" if rim else p.get("sh", "#2f5fa8"))
			for xy in [[14, 10], [15, 10], [14, 11], [15, 11]]:
				_px(img, xy[0], xy[1], "#e6c35c")
		"bow":
			for xy in [[15, 3], [16, 4], [16, 5], [17, 6], [17, 7], [17, 8], [17, 9], [17, 10], [17, 11], [16, 12], [16, 13], [15, 14]]:
				_px(img, xy[0], xy[1], "#8a5a2a")
			for y in range(4, 14):
				_px(img, 15, y, "#e8e0d0")
		"staff":
			for y in range(2, 17):
				_px(img, 15, y, "#7a5530")
			for x in range(14, 17):
				for y in range(0, 3):
					_px(img, x, y, p.get("o", "#ffffff"))
			_px(img, 15, 1, "#ffffff")
		"claw":
			for xy in [[14, 10], [15, 9], [15, 11], [16, 10], [16, 12]]:
				_px(img, xy[0], xy[1], "#e8e0c8")
	return img


static func icon_image(kind: String) -> Image:
	var img := Image.create(18, 18, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in 18:
		for x in 18:
			var col := ""
			var d := Vector2(x - 8.5, y - 10).length()
			match kind:
				"fire":
					if d < 2.5: col = "#fff2a8"
					elif d < 4.2: col = "#ffb347"
					elif d < 6.0: col = "#ff5a2a"
					elif y < 10 and absf(x - 8.5) < (y - 1) * 0.55 and (x + y) % 3 != 0: col = "#ff7a2a"
				"ice":
					var m := absf(x - 8.5) + absf(y - 9) * 0.45
					if m < 2.0: col = "#ffffff"
					elif m < 4.2: col = "#9fe3ff"
					elif m < 5.0: col = "#4fa8e8"
				"moon":
					var a := Vector2(x - 8.5, y - 9).length()
					var b := Vector2(x - 11, y - 6.5).length()
					if a < 7.0 and b >= 5.5: col = "#eef1ff" if a < 5.5 else "#a9b8ff"
				"soul":
					var a2 := Vector2(x - 8.5, y - 9).length()
					if a2 < 2.0: col = "#e6ffd6"
					elif a2 > 3.5 and a2 < 6.0 and fmod((atan2(y - 9, x - 8.5) + PI) * 2.5, 3.0) < 2.0: col = "#9cff6a"
			if col != "":
				img.set_pixel(x, y, Color(col))
	return img


static func scaled(img: Image, s: int) -> ImageTexture:
	var c := img.duplicate() as Image
	c.resize(img.get_width() * s, img.get_height() * s, Image.INTERPOLATE_NEAREST)
	return ImageTexture.create_from_image(c)


## Stone floor tile, 16x16, slightly varied.
static func stone_tile(seed_value: int) -> Image:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for ty in 4:
		for tx in 4:
			var base := Color("#3e3142").lerp(Color("#2c2230"), rng.randf())
			for y in 16:
				for x in 16:
					var c := base
					if x == 0 or y == 0:
						c = Color("#1a131d")
					elif x == 1 or y == 1:
						c = base.lightened(0.12)
					elif rng.randf() < 0.08:
						c = base.darkened(0.15)
					img.set_pixel(tx * 16 + x, ty * 16 + y, c)
	return img


static func brick_wall(seed_value: int) -> Image:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for row in 8:
		var off := 8 if row % 2 else 0
		for bx in range(-1, 5):
			var base := Color("#4b3d52").lerp(Color("#33283a"), rng.randf())
			for y in 8:
				for x in 16:
					var px := bx * 16 + x + off
					if px < 0 or px >= 64:
						continue
					var c := base
					if x == 0 or y == 7:
						c = Color("#191219")
					elif y == 0:
						c = base.lightened(0.1)
					elif rng.randf() < 0.06:
						c = base.darkened(0.2)
					img.set_pixel(px, row * 8 + y, c)
	return img
