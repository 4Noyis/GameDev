class_name UnitView
extends Node3D
## One unit on the field: a billboarded pixel sprite lit by the scene,
## a blob shadow, and a pixel health/mana/star bar.

const PIXEL_SIZE := 0.075
const BAR_W := 24
const BAR_H := 8

var sprite: Sprite3D
var bar: Sprite3D
var _bar_img: Image
var _bar_tex: ImageTexture
var _side := 0
var _star := 1
var _has_mana := false
var _last := Vector2(-1, -1)
var _ring: MeshInstance3D


func setup(data: UnitData, star: int, side: int, tex: Texture2D, has_mana: bool) -> void:
	_side = side
	_star = star
	_has_mana = has_mana
	var scale_k := (1.3 if data.big else 1.0) * (0.9 if data.short else 1.0)

	var shadow := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(0.9, 0.45) * scale_k
	qm.orientation = PlaneMesh.FACE_Y
	shadow.mesh = qm
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.albedo_texture = _blob_texture()
	sm.albedo_color = Color(0, 0, 0, 0.55)
	shadow.material_override = sm
	shadow.position.y = 0.01
	add_child(shadow)

	_ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.44
	tm.outer_radius = 0.52
	_ring.mesh = tm
	_ring.scale = Vector3(1.0, 0.05, 0.7) * scale_k
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.albedo_color = Color(1.0, 0.42, 0.24)
	rm.emission_enabled = true
	rm.emission = Color(1.0, 0.42, 0.24)
	_ring.material_override = rm
	_ring.position.y = 0.03
	_ring.visible = false
	add_child(_ring)

	sprite = Sprite3D.new()
	sprite.texture = tex
	sprite.pixel_size = PIXEL_SIZE * scale_k
	sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sprite.shaded = true
	sprite.centered = true
	sprite.offset = Vector2(0.0, 9.0 - 0.5)
	sprite.flip_h = side == 1
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(sprite)

	_bar_img = Image.create(BAR_W, BAR_H, false, Image.FORMAT_RGBA8)
	_bar_tex = ImageTexture.create_from_image(_bar_img)
	bar = Sprite3D.new()
	bar.texture = _bar_tex
	bar.pixel_size = 0.04
	bar.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	bar.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	bar.no_depth_test = true
	bar.render_priority = 5
	bar.shaded = false
	bar.position.y = 18.0 * PIXEL_SIZE * scale_k + 0.25
	add_child(bar)
	set_bars(1.0, 0.0)


static var _blob: ImageTexture


static func _blob_texture() -> ImageTexture:
	if _blob == null:
		var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
		for y in 32:
			for x in 32:
				var d := Vector2(x - 15.5, y - 15.5).length() / 16.0
				img.set_pixel(x, y, Color(1, 1, 1, clampf(1.0 - d, 0.0, 1.0)))
		_blob = ImageTexture.create_from_image(img)
	return _blob


func set_bars(hp_frac: float, mana_frac: float) -> void:
	var key := Vector2(snappedf(hp_frac, 0.02), snappedf(mana_frac, 0.05))
	if key == _last:
		return
	_last = key
	_bar_img.fill(Color(0, 0, 0, 0))
	var gold := Color("#f4c95d")
	var start := BAR_W / 2 - (_star * 3 - 1) / 2
	for s in _star:
		for dx in 2:
			for dy in 2:
				_bar_img.set_pixel(start + s * 3 + dx, dy, gold)
	for x in BAR_W:
		for y in range(3, BAR_H):
			_bar_img.set_pixel(x, y, Color(0.04, 0.02, 0.05, 0.9))
	var hp_col := Color("#ff5d5d") if _side == 1 else Color("#6fdc8c")
	for x in roundi((BAR_W - 2) * clampf(hp_frac, 0.0, 1.0)):
		for y in range(4, 6):
			_bar_img.set_pixel(1 + x, y, hp_col)
	if _has_mana:
		for x in roundi((BAR_W - 2) * clampf(mana_frac, 0.0, 1.0)):
			_bar_img.set_pixel(1 + x, 6, Color("#55b8ff"))
	_bar_tex.update(_bar_img)


func set_selected(on: bool) -> void:
	_ring.visible = on


func set_state(face: int, flash: bool, slowed: bool, dead_time: float, dead: bool) -> void:
	sprite.flip_h = face < 0
	var c := Color.WHITE
	if flash:
		c = Color(3.0, 3.0, 3.0)
	elif slowed:
		c = Color(0.6, 0.9, 1.6)
	if dead:
		c.a = clampf(1.0 - dead_time * 2.0, 0.0, 1.0)
		sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
		bar.visible = false
		visible = c.a > 0.0
	sprite.modulate = c
