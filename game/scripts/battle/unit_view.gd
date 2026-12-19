class_name UnitView
extends Node3D
## One unit on the field: a pre-rendered 8-direction animated sprite lit by
## the scene (the placeholder pixel sprite when a unit has no sheet yet),
## a blob shadow, and a pixel health/mana/star bar.

const PIXEL_SIZE := 0.075
const BAR_W := 24
const BAR_H := 8
## World height of a unit sprite (feet to head) before the big/short factors.
const UNIT_HEIGHT := 1.75
## Pre-rendered sprites carry their own lighting; a warm tint sits them in the firelit room.
const SPRITE_TINT := Color(1.0, 0.86, 0.72)

var sprite: SpriteBase3D
var _anim: AnimatedSprite3D
var _dir := 0
var _prev_pos := Vector3.INF
var _attack_left := 0.0
var _dying := false
var _tint := Color.WHITE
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

	var sheet := CharacterSprites.load_unit(data.id)
	var top := 18.0 * PIXEL_SIZE * scale_k
	if sheet.is_empty():
		var s3 := Sprite3D.new()
		s3.texture = tex
		s3.pixel_size = PIXEL_SIZE * scale_k
		s3.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		s3.offset = Vector2(0.0, 9.0 - 0.5)
		s3.flip_h = side == 1
		sprite = s3
	else:
		_anim = AnimatedSprite3D.new()
		_anim.sprite_frames = sheet.frames
		var h: float = UNIT_HEIGHT * scale_k
		_anim.pixel_size = h / sheet.height_px
		_anim.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		var cell: Vector2 = sheet.cell
		var foot: Vector2 = sheet.foot
		_anim.offset = Vector2(cell.x / 2.0 - foot.x, foot.y - cell.y / 2.0)
		sprite = _anim
		top = h
	sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sprite.shaded = _anim == null
	if _anim != null:
		_tint = SPRITE_TINT
		sprite.modulate = _tint
	sprite.centered = true
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(sprite)
	if _anim != null:
		face_toward(Vector3(1.0 if side == 0 else -1.0, 0.0, 0.0))
		_play("idle")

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
	bar.position.y = top + 0.25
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


## Turns the sprite to the 8-way direction closest to a world-space heading
## as it appears on screen.
func face_toward(world_dir: Vector3) -> void:
	if _anim == null or world_dir.length_squared() < 0.0001:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var a := cam.unproject_position(global_position)
	var b := cam.unproject_position(global_position + world_dir.normalized())
	var d := CharacterSprites.dir_index(b - a)
	if d != _dir:
		_dir = d
		_play(_anim.animation.get_slice("_", 0), true)


func play_attack() -> void:
	if _anim == null or _dying:
		return
	_attack_left = 0.45
	_play("attack")


func _play(anim: String, keep_frame := false) -> void:
	var name := "%s_%d" % [anim, _dir]
	if _anim.animation == name:
		return
	var f := _anim.frame
	var p := _anim.frame_progress
	_anim.play(name)
	if keep_frame:
		_anim.set_frame_and_progress(mini(f, _anim.sprite_frames.get_frame_count(name) - 1), p)


func set_state(face: int, flash: bool, slowed: bool, dead_time: float, dead: bool, dt := 0.0) -> void:
	if _anim == null:
		sprite.flip_h = face < 0
	else:
		var moved := _prev_pos != Vector3.INF and position.distance_to(_prev_pos) > 0.002
		_prev_pos = position
		_attack_left = maxf(0.0, _attack_left - dt)
		if dead:
			if not _dying:
				_dying = true
				_play("die")
		elif _attack_left > 0.0:
			_play("attack")
		else:
			_play("walk" if moved else "idle")
	var c := _tint
	if flash:
		c = Color(3.0, 3.0, 3.0)
	elif slowed:
		c = Color(0.6, 0.9, 1.6)
	if dead:
		# Animated units play their death first, then fade.
		var fade_at := 0.0 if _anim == null else 0.9
		c.a = clampf(1.0 - (dead_time - fade_at) * 2.0, 0.0, 1.0)
		sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
		bar.visible = false
		visible = c.a > 0.0
	sprite.modulate = c
