class_name Arena
extends Node3D
## Grimdark gothic dungeon seen through a pseudo-isometric orthographic camera:
## low ambient, firelight, fog and contrast. Units are 2D sprites in this
## 3D space (pre-rendered sprites later). Maps the sim's 2D field to 3D.

const FIELD_CENTER := Vector2(480.0, 300.0)
const FIELD_SCALE := Vector2(1.0 / 64.0, 1.0 / 48.0)
## Bench: a row in front of the player's lines, nearer the camera, in field units.
const BENCH_Y := 478.0

var camera: Camera3D
var slot_rings: Array = []   # [side][i] -> MeshInstance3D
var bench_rings: Array = []
var _torches: Array = []
var _time := 0.0


func _ready() -> void:
	_build_environment()
	_build_room()
	_build_slots()
	_build_dust()


static func to_world(p: Vector2) -> Vector3:
	return Vector3((p.x - FIELD_CENTER.x) * FIELD_SCALE.x, 0.0, (p.y - FIELD_CENTER.y) * FIELD_SCALE.y)


func _mat(tex: Texture2D, uv: Vector3, color := Color.WHITE) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.albedo_color = color
	m.uv1_scale = uv
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	m.roughness = 0.92
	return m


func _box(size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
	return mi


func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#0d0910")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	# Grimdark: very low cold ambient, light comes from fire; high contrast.
	env.ambient_light_color = Color("#2a2433")
	env.ambient_light_energy = 0.22
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.0
	env.fog_enabled = true
	env.fog_light_color = Color("#0c0809")
	env.fog_density = 0.03
	env.ssao_enabled = true
	env.ssao_intensity = 2.5
	env.adjustment_enabled = true
	env.adjustment_saturation = 0.78
	env.adjustment_contrast = 1.18
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	# Pseudo-isometric: orthographic camera, 45° yaw, 30° pitch (2:1 diamond floor).
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 10.5
	camera.near = 0.1
	camera.far = 100.0
	add_child(camera)
	var target := Vector3(-0.2, 0.0, 1.5)
	var dir := Vector3(sin(deg_to_rad(45.0)), 0.0, cos(deg_to_rad(45.0))) * cos(deg_to_rad(30.0)) + Vector3(0.0, sin(deg_to_rad(30.0)), 0.0)
	camera.position = target + dir * 30.0
	camera.look_at(target)

	var moon := DirectionalLight3D.new()
	moon.light_color = Color("#7f8fb8")
	moon.light_energy = 0.12
	moon.shadow_enabled = true
	moon.rotation_degrees = Vector3(-60.0, 30.0, 0.0)
	add_child(moon)

	# Pools of firelight over each army.
	for x in [-3.0, 3.0]:
		var pool := OmniLight3D.new()
		pool.light_color = Color(1.0, 0.5, 0.28) if x < 0.0 else Color(0.85, 0.55, 0.45)
		pool.light_energy = 2.6
		pool.omni_range = 7.0
		pool.omni_attenuation = 1.2
		pool.shadow_enabled = true
		pool.position = Vector3(x, 3.2, 1.4)
		add_child(pool)


func _build_room() -> void:
	# Outer floor: cobblestone; the fighting ground is an inset of monastery stone.
	_plane(Vector2(20.0, 12.0), Vector3(0.0, 0.0, 1.0), _pbr("cobblestone_floor_04", Vector3(7.0, 4.2, 1.0)))
	_plane(Vector2(11.0, 5.6), Vector3(0.0, 0.004, 0.2), _pbr("monastery_stone_floor", Vector3(3.6, 1.8, 1.0)))
	# Walkway of slabs along the back wall, under the pillars.
	_plane(Vector2(20.0, 1.6), Vector3(0.0, 0.006, -2.6), _pbr("slab_tiles", Vector3(10.0, 0.8, 1.0), Color(0.8, 0.8, 0.8)))
	# Planked dais under the bench.
	_plane(Vector2(6.8, 2.2), Vector3(-3.2, 0.006, 3.7), _pbr("Planks037A", Vector3(3.0, 1.0, 1.0), Color(0.75, 0.7, 0.65)))

	var wall := _pbr("castle_wall_slates", Vector3(7.0, 2.1, 1.0))
	_box(Vector3(20.0, 6.0, 0.6), Vector3(0.0, 3.0, -3.6), wall)
	var pillar := _pbr("Rock030", Vector3(0.6, 2.4, 1.0), Color(0.85, 0.8, 0.8))
	var plinth := _pbr("Rock058", Vector3(0.8, 0.3, 1.0))
	for x in [-7.2, 0.0, 7.2]:
		_box(Vector3(0.9, 5.6, 0.9), Vector3(x, 2.8, -3.0), pillar)
		_box(Vector3(1.2, 0.35, 1.2), Vector3(x, 0.17, -3.0), plinth)
	# Only the far walls: the camera looks in from the open near corner.
	_box(Vector3(0.6, 6.0, 12.0), Vector3(-10.0, 3.0, 2.0), _pbr("mossy_stone_wall", Vector3(4.0, 2.0, 1.0)))

	_banner(Vector3(-4.6, 3.3, -3.28), Color("#2f5fa8"), Color("#e6c35c"))
	_banner(Vector3(4.6, 3.3, -3.28), Color("#4e6b2c"), Color("#d9d4c3"))
	for x in [-2.6, 2.6]:
		_torch(Vector3(x, 2.4, -3.28), "torch")
	_torch(Vector3(-9.68, 2.4, 0.5), "torch_side")

	# Props around the edges, clear of the fighting ground.
	_prop("gothic_statue", Vector3(-4.6, 0.0, -2.75), 0.0, 1.05)
	_prop("gothic_statue", Vector3(4.6, 0.0, -2.75), 0.0, 1.05)
	_prop("wooden_barrels_01", Vector3(-8.7, 0.0, -1.9), 30.0)
	_prop("wine_barrel_01", Vector3(-9.1, 0.0, 1.6), 0.0)
	_prop("wooden_crate_01", Vector3(-8.6, 0.0, 3.1), 75.0)
	_prop("wooden_bucket_01", Vector3(-7.8, 0.0, 3.9), 0.0)
	_prop("treasure_chest", Vector3(8.2, 0.0, -1.8), -35.0)
	_prop("rock_moss_set_01", Vector3(9.0, 0.0, 0.4), 20.0, 0.6)
	_prop("stone_fire_pit", Vector3(7.3, 0.0, 2.7), 0.0)
	_fire(Vector3(7.3, 0.25, 2.7))
	for x in [-6.4, 0.4]:
		_lamp_stand(Vector3(x, 0.0, 3.9))


func _plane(size: Vector2, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = size
	mi.mesh = pm
	mi.material_override = mat
	mi.position = pos
	add_child(mi)


## PBR material from a texture set in art/textures/<id>/ (Poly Haven or ambientCG naming).
func _pbr(id: String, uv: Vector3, tint := Color.WHITE) -> StandardMaterial3D:
	var dir := "res://art/textures/%s/" % id
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.uv1_scale = uv
	m.normal_enabled = true
	if ResourceLoader.exists(dir + "%s_diff_1k.jpg" % id):
		m.albedo_texture = load(dir + "%s_diff_1k.jpg" % id)
		m.normal_texture = load(dir + "%s_nor_gl_1k.jpg" % id)
		var arm: Texture2D = load(dir + "%s_arm_1k.jpg" % id)
		m.roughness_texture = arm
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		m.ao_enabled = true
		m.ao_texture = arm
		m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	else:
		m.albedo_texture = load(dir + "%s_1K-JPG_Color.jpg" % id)
		m.normal_texture = load(dir + "%s_1K-JPG_NormalGL.jpg" % id)
		m.roughness_texture = load(dir + "%s_1K-JPG_Roughness.jpg" % id)
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GRAYSCALE
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m


func _prop(id: String, pos: Vector3, yaw_deg: float, scl := 1.0) -> void:
	var scene: PackedScene = load("res://art/models/%s/%s.gltf" % [id, id])
	var n: Node3D = scene.instantiate()
	n.position = pos
	n.rotation_degrees.y = yaw_deg
	n.scale = Vector3.ONE * scl
	add_child(n)


func _sprite_prop(file: String, height: float) -> Sprite3D:
	var sp := Sprite3D.new()
	sp.texture = load("res://art/props/torches/%s.png" % file)
	sp.pixel_size = height / float(sp.texture.get_height())
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sp.shaded = true
	add_child(sp)
	return sp


func _flame(pos: Vector3, energy: float, rng: float) -> void:
	var flame := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.11
	sm.height = 0.3
	flame.mesh = sm
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.albedo_color = Color(1.0, 0.6, 0.25)
	fm.emission_enabled = true
	fm.emission = Color(1.0, 0.55, 0.2)
	fm.emission_energy_multiplier = 6.0
	flame.material_override = fm
	flame.position = pos
	add_child(flame)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.58, 0.3)
	light.light_energy = energy
	light.omni_range = rng
	light.shadow_enabled = true
	light.position = pos + Vector3(0.0, 0.1, 0.4)
	add_child(light)
	_torches.append([light, flame, randf() * 10.0, energy])


## Fire in the stone pit: a light, a glowing core and rising embers.
func _fire(pos: Vector3) -> void:
	_flame(pos + Vector3(0.0, 0.15, 0.0), 3.0, 7.0)
	var p := CPUParticles3D.new()
	p.amount = 40
	p.lifetime = 1.2
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.35
	p.direction = Vector3.UP
	p.spread = 15.0
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 1.4
	p.gravity = Vector3.ZERO
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	var qm := QuadMesh.new()
	qm.size = Vector2(0.22, 0.22)
	var m := StandardMaterial3D.new()
	var glow := GradientTexture2D.new()
	glow.fill = GradientTexture2D.FILL_RADIAL
	glow.fill_from = Vector2(0.5, 0.5)
	glow.fill_to = Vector2(1.0, 0.5)
	var gg := Gradient.new()
	gg.set_color(0, Color(1, 1, 1, 1))
	gg.set_color(1, Color(1, 1, 1, 0))
	glow.gradient = gg
	m.albedo_texture = glow
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.vertex_color_use_as_albedo = true
	qm.material = m
	p.mesh = qm
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.75, 0.3, 0.9))
	g.set_color(1, Color(0.8, 0.15, 0.05, 0.0))
	p.color_ramp = g
	p.position = pos
	add_child(p)


func _lamp_stand(pos: Vector3) -> void:
	var sp := _sprite_prop("lamp_stand", 1.9)
	sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sp.position = pos + Vector3(0.0, 0.95, 0.0)
	_flame(pos + Vector3(0.0, 1.78, 0.0), 1.4, 4.0)


func _banner(pos: Vector3, col: Color, emblem: Color) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 1.0
	_box(Vector3(1.1, 2.0, 0.05), pos, m)
	var e := StandardMaterial3D.new()
	e.albedo_color = emblem
	e.emission_enabled = true
	e.emission = emblem
	e.emission_energy_multiplier = 0.3
	_box(Vector3(0.36, 0.36, 0.06), pos + Vector3(0.0, 0.3, 0.02), e)
	var rod := StandardMaterial3D.new()
	rod.albedo_color = Color("#6b4a2a")
	_box(Vector3(1.4, 0.08, 0.08), pos + Vector3(0.0, 1.04, 0.0), rod)


## Iron wall torch: a sprite on the wall with a flame in its cup.
func _torch(pos: Vector3, file: String) -> void:
	var sp := _sprite_prop(file, 0.95)
	sp.position = pos
	if file == "torch_side":
		sp.rotation_degrees.y = 90.0
	_flame(pos + Vector3(0.0, 0.38, 0.12), 2.6, 9.0)


static func bench_pos(i: int) -> Vector2:
	return Vector2(120.0 + i * 62.0, BENCH_Y)


func _ring_mesh(pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.42
	tm.outer_radius = 0.5
	tm.rings = 24
	mi.mesh = tm
	mi.scale = Vector3(1.0, 0.05, 0.7)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(1, 1, 1, 0.3)
	mi.material_override = m
	mi.position = pos + Vector3(0.0, 0.02, 0.0)
	add_child(mi)
	return mi


func _build_slots() -> void:
	for side in 2:
		var row: Array = []
		for i in 6:
			row.append(_ring_mesh(to_world(BattleSim.slot_pos(side, i))))
		slot_rings.append(row)

	# Bench: a dark wooden platform behind the player's lines.
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color("#2b1d16")
	wood.roughness = 0.85
	var trim := StandardMaterial3D.new()
	trim.albedo_color = Color("#5a4126")
	trim.metallic = 0.3
	var a := to_world(bench_pos(0))
	var b := to_world(bench_pos(5))
	var mid := (a + b) / 2.0
	var length := b.x - a.x + 1.2
	_box(Vector3(length, 0.14, 1.4), Vector3(mid.x, 0.07, mid.z), wood)
	_box(Vector3(0.12, 0.05, 1.5), Vector3(a.x - 0.6, 0.16, mid.z), trim)
	_box(Vector3(0.12, 0.05, 1.5), Vector3(b.x + 0.6, 0.16, mid.z), trim)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.6, 0.35)
	lamp.light_energy = 1.6
	lamp.omni_range = 4.5
	lamp.position = mid + Vector3(0.0, 2.2, 0.4)
	add_child(lamp)
	for i in 6:
		var r := _ring_mesh(to_world(bench_pos(i)) + Vector3(0.0, 0.14, 0.0))
		bench_rings.append(r)
	_floor_label("yedek", Vector3(mid.x + 0.4, 0.2, mid.z + 1.15))


func _floor_label(text: String, pos: Vector3) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = 40
	l.pixel_size = 0.006
	l.modulate = Color(1, 1, 1, 0.55)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position = pos
	add_child(l)


func _build_dust() -> void:
	var p := CPUParticles3D.new()
	p.amount = 60
	p.lifetime = 8.0
	p.preprocess = 8.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(9.0, 2.5, 4.0)
	p.direction = Vector3(0.0, 1.0, 0.0)
	p.spread = 30.0
	p.initial_velocity_min = 0.05
	p.initial_velocity_max = 0.15
	p.gravity = Vector3.ZERO
	var qm := QuadMesh.new()
	qm.size = Vector2(0.03, 0.03)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_color = Color(1.0, 0.85, 0.7, 0.5)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qm.material = m
	p.mesh = qm
	p.position = Vector3(0.0, 2.5, 1.0)
	add_child(p)


func _process(delta: float) -> void:
	_time += delta
	for t in _torches:
		var f: float = sin(_time * 11.0 + t[2]) * 0.5 + sin(_time * 17.3 + t[2] * 2.0) * 0.5
		t[0].light_energy = t[3] * (1.0 + f * 0.13)
		t[1].scale = Vector3(1.0, 1.0 + f * 0.12, 1.0)


## Shows slot rings in prep; highlights where the selected unit can go.
func update_slots(visible_rings: bool, highlight: bool) -> void:
	for side in 2:
		for i in 6:
			var mi: MeshInstance3D = slot_rings[side][i]
			mi.visible = visible_rings
			var m: StandardMaterial3D = mi.material_override
			if side == 1:
				m.albedo_color = Color(0.6, 1.0, 0.4, 0.18)
			else:
				m.albedo_color = Color(1.0, 0.42, 0.24, 0.9) if highlight else Color(1, 0.93, 1, 0.35)
	for mi in bench_rings:
		mi.visible = visible_rings
		var m: StandardMaterial3D = mi.material_override
		m.albedo_color = Color(1.0, 0.42, 0.24, 0.9) if highlight else Color(0.85, 0.7, 0.5, 0.3)


## Player board or bench slot under the mouse, by screen distance to the slot
## or to the unit's body. Returns {} or {kind: "board"/"bench", index}.
func pick(mouse: Vector2) -> Dictionary:
	var best := {}
	var best_d := 60.0
	for kind in ["board", "bench"]:
		for i in 6:
			var w := to_world(BattleSim.slot_pos(0, i) if kind == "board" else bench_pos(i))
			for h in [0.0, 0.7]:
				var d := camera.unproject_position(w + Vector3(0.0, h, 0.0)).distance_to(mouse)
				if d < best_d:
					best_d = d
					best = {"kind": kind, "index": i}
	return best


# ---------- effects ----------

func float_text(pos: Vector3, text: String, color: Color, size := 56) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.outline_size = 14
	l.outline_modulate = Color(0.05, 0.03, 0.06, 0.9)
	l.modulate = color
	l.pixel_size = 0.006
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.render_priority = 10
	l.position = pos + Vector3(randf_range(-0.15, 0.15), 0.0, 0.0)
	add_child(l)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(l, "position:y", l.position.y + 0.7, 0.9)
	tw.tween_property(l, "modulate:a", 0.0, 0.9).set_delay(0.3)
	tw.chain().tween_callback(l.queue_free)


func ring(pos: Vector3, color: Color, radius := 1.0) -> void:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.85
	tm.outer_radius = 1.0
	mi.mesh = tm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = 2.0
	mi.material_override = m
	mi.position = pos + Vector3(0.0, 0.05, 0.0)
	mi.scale = Vector3(0.2, 0.05, 0.14) * radius
	add_child(mi)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3(1.0, 0.05, 0.7) * radius, 0.45)
	tw.tween_property(m, "albedo_color:a", 0.0, 0.45)
	tw.chain().tween_callback(mi.queue_free)


func burst(pos: Vector3, color: Color) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = true
	p.amount = 18
	p.lifetime = 0.7
	p.explosiveness = 1.0
	p.direction = Vector3(0.0, 1.0, 0.0)
	p.spread = 70.0
	p.initial_velocity_min = 1.5
	p.initial_velocity_max = 3.0
	p.gravity = Vector3(0.0, -6.0, 0.0)
	var bm := BoxMesh.new()
	bm.size = Vector3(0.06, 0.06, 0.06)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = 1.5
	bm.material = m
	p.mesh = bm
	p.position = pos + Vector3(0.0, 0.6, 0.0)
	add_child(p)
	get_tree().create_timer(1.2).timeout.connect(p.queue_free)


func puff(pos: Vector3, color: Color) -> void:
	ring(pos, color, 0.9)
	burst(pos, color)
