class_name CharacterSprites
extends RefCounted
## Loads the pre-rendered 8-direction sheets in art/characters/<id>/ into
## SpriteFrames. Sheets: one PNG per animation, rows = directions in
## sheet.json's direction_order (S, SW, W, NW, N, NE, E, SE), columns = frames.
## Animations are named "<anim>_<dir index>".

const DIR := "res://art/characters/%s/"
const ANIMS := ["idle", "walk", "attack", "die"]

static var _cache: Dictionary = {}


## Returns {frames: SpriteFrames, height_px, foot: Vector2, cell: Vector2, portrait: Texture2D},
## or {} when the unit has no sheet yet.
static func load_unit(id: String) -> Dictionary:
	if _cache.has(id):
		return _cache[id]
	var info := {}
	var path := (DIR % id) + "sheet.json"
	if FileAccess.file_exists(path):
		info = _build(id, JSON.parse_string(FileAccess.get_file_as_string(path)))
	_cache[id] = info
	return info


static func _build(id: String, meta: Dictionary) -> Dictionary:
	var cell := Vector2(meta.cell[0], meta.cell[1])
	var dirs: int = int(meta.get("directions", 8))
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	for anim in ANIMS:
		var a: Dictionary = meta.anims.get(anim, meta.anims.get("idle", {}))
		var file: String = anim if meta.anims.has(anim) else "idle"
		var tex: Texture2D = load((DIR % id) + file + ".png")
		var count: int = int(a.get("frames", 1))
		for d in dirs:
			var name := "%s_%d" % [anim, d]
			frames.add_animation(name)
			frames.set_animation_speed(name, float(a.get("fps", 8.0)))
			frames.set_animation_loop(name, anim == "idle" or anim == "walk")
			for k in count:
				var at := AtlasTexture.new()
				at.atlas = tex
				at.region = Rect2(Vector2(k * cell.x, d * cell.y), cell)
				frames.add_frame(name, at)
	# Feet and visible height from the first idle frame facing the camera:
	# the opaque pixels' bounding box, so per-pack anchors need not be exact.
	var idle: Texture2D = load((DIR % id) + ("idle" if meta.anims.has("idle") else "walk") + ".png")
	var img := idle.get_image()
	if img.is_compressed():
		img.decompress()
	var frame0 := img.get_region(Rect2i(Vector2i.ZERO, Vector2i(cell)))
	var used := frame0.get_used_rect()
	if used.size.y <= 0:
		used = Rect2i(Vector2i.ZERO, Vector2i(cell))
	var foot := Vector2(used.position.x + used.size.x / 2.0, used.end.y - 2)
	var crop := frame0.get_region(Rect2i(used.position, Vector2i(used.size.x, mini(used.size.y, used.size.x))))
	return {
		"frames": frames,
		"height_px": float(used.size.y),
		"foot": foot,
		"cell": cell,
		"portrait": ImageTexture.create_from_image(crop),
	}


## Index into the sheet's direction order for a screen-space heading
## (x right, y down): 0 = S (towards the camera), clockwise S, SW, W, ...
static func dir_index(screen_dir: Vector2) -> int:
	if screen_dir.length_squared() < 0.0001:
		return 0
	var a := atan2(screen_dir.x, screen_dir.y)
	return posmod(int(round(-a / (PI / 4.0))), 8)
