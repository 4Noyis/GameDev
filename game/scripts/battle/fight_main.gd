extends Node3D
## Runs one fight: connects FightState / BattleSim (rules) to Arena,
## UnitView and FightUI (visuals). Pass `-- --autoplay` to let a bot play.

const CFG: FightConfig = preload("res://data/fight_demo.tres")
const ENEMY_REVEAL_DELAY := 0.75

var state: FightState
var sim: BattleSim
var arena: Arena
var audio: AudioDirector
var ui: FightUI
var phase := "prep"
var speed := 1
var selection: Dictionary = {}
var enemy_preview = null
var views: Dictionary = {}
## Mouse press on a board unit that may turn into a drag: {index, pos}.
var _press: Dictionary = {}
var proj_views: Dictionary = {}
var autoplay := false
var _tex: Dictionary = {}
var _icons: Dictionary = {}
var quality := GraphicsQuality.DEFAULT


func _ready() -> void:
	autoplay = "--autoplay" in OS.get_cmdline_user_args()
	arena = Arena.new()
	add_child(arena)
	audio = AudioDirector.new()
	add_child(audio)
	ui = FightUI.new()
	ui.icon_provider = ui_icon
	add_child(ui)
	ui.setup(CFG, _portrait(CFG.player_commander), _portrait(CFG.enemy_commander))
	ui.card_pressed.connect(_on_card)
	ui.ready_pressed.connect(_on_ready)
	ui.reroll_pressed.connect(_on_reroll)
	ui.sell_pressed.connect(_on_sell)
	ui.cancel_pressed.connect(_on_cancel)
	ui.speed_changed.connect(_on_speed)
	ui.next_pressed.connect(_on_next)
	ui.quality_pressed.connect(_on_quality)
	quality = GraphicsQuality.load_level()
	_apply_quality()
	get_viewport().size_changed.connect(_apply_quality)
	ui.bench_pressed.connect(_on_bench_pressed)
	ui.roster_dropped.connect(_on_roster_drop)
	ui.field.accepts = _field_accepts
	ui.field.dropped.connect(_on_field_drop)
	ui.field.drag_ended.connect(func(): arena.set_hover(-1))
	state = FightState.new(CFG)
	state.changed.connect(_refresh)
	state.new_game()
	ui.show_banner("Tur %d · Hazırlık" % state.round_no)
	if autoplay:
		_autoplay_prep()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_take_shots(a.trim_prefix("--shots="))


## Debug: `-- --autoplay --shots=/abs/dir` saves screenshots at fixed times, then quits.
func _take_shots(dir: String) -> void:
	var start := Time.get_ticks_msec() / 1000.0
	for t in [1.0, 4.5, 9.0, 13.0, 18.0]:
		var wait: float = t - (Time.get_ticks_msec() / 1000.0 - start)
		if wait > 0.0:
			await get_tree().create_timer(wait).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/shot_%04.1f.png" % [dir, t])
	get_tree().quit()


# ---------- textures ----------

func unit_tex(id: String) -> Texture2D:
	if not _tex.has(id):
		_tex[id] = ImageTexture.create_from_image(PixelArt.unit_image(CFG.unit(id).palette))
	return _tex[id]


func ui_icon(id: String) -> Texture2D:
	if not _icons.has(id):
		var card_art := "res://art/cards/%s.jpg" % id
		var sheet := {} if CFG.is_spell(id) else CharacterSprites.load_unit(id)
		if ResourceLoader.exists(card_art):
			_icons[id] = load(card_art)
		elif CFG.is_spell(id) and CFG.spell(id).icon_path != "":
			_icons[id] = load(CFG.spell(id).icon_path)
		elif not sheet.is_empty():
			_icons[id] = sheet.portrait
		else:
			var img := PixelArt.icon_image(CFG.spell(id).icon_kind) if CFG.is_spell(id) else PixelArt.unit_image(CFG.unit(id).palette)
			_icons[id] = PixelArt.scaled(img, 4)
	return _icons[id]


func _portrait(c: CommanderData) -> Texture2D:
	var art := "res://art/cards/commander_%s.jpg" % c.id
	if ResourceLoader.exists(art):
		return load(art)
	return PixelArt.scaled(PixelArt.unit_image(c.palette), 5)


# ---------- views ----------

func _clear_views() -> void:
	for v in views.values():
		v.queue_free()
	views.clear()
	for v in proj_views.values():
		v.queue_free()
	proj_views.clear()


func _add_view(data: UnitData, star: int, side: int, pos: Vector2, has_mana: bool) -> UnitView:
	var v := UnitView.new()
	add_child(v)
	v.setup(data, star, side, unit_tex(data.id), has_mana)
	v.position = Arena.to_world(pos)
	return v


func _rebuild_static() -> void:
	_clear_views()
	var boards := [state.board, enemy_preview if enemy_preview != null else state.eboard]
	for side in 2:
		for i in FightState.BOARD_SIZE:
			var u = boards[side][i]
			if u == null:
				continue
			var v := _add_view(CFG.unit(u.id), u.star, side, BattleSim.slot_pos(side, i), false)
			v.set_selected(side == 0 and selection.get("kind", "") == "board" and selection.get("index", -1) == i)
			views["%d_%d" % [side, i]] = v
	arena.update_slots(true, phase == "prep" and not selection.is_empty())


func _refresh() -> void:
	if phase == "prep" or phase == "enemy":
		_rebuild_static()
	ui.refresh(state, phase, selection)


# ---------- prep input ----------

func _unhandled_input(event: InputEvent) -> void:
	if phase != "prep":
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var hit := arena.pick(event.position)
		if event.pressed:
			_press = {"index": hit.index, "pos": event.position} if not hit.is_empty() and state.board[hit.index] != null else {}
			if hit.is_empty() and not selection.is_empty():
				selection = {}
				_refresh()
		else:
			# Released without dragging: a click.
			if not hit.is_empty():
				_click_slot(hit.kind, hit.index)
			_press = {}
	elif event is InputEventMouseMotion and not _press.is_empty() and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		if event.position.distance_to(_press.pos) > 12.0:
			var i: int = _press.index
			_press = {}
			selection = {}
			ui.field.begin_drag({"type": "unit", "kind": "board", "index": i}, ui_icon(state.board[i].id))
	elif event.is_action_pressed("ui_cancel") and not selection.is_empty():
		selection = {}
		_refresh()


## Click on a board or bench slot: select a unit, or move/swap the selected one there.
func _click_slot(kind: String, i: int) -> void:
	var arr: Array = state.board if kind == "board" else state.bench
	if selection.is_empty():
		if arr[i] != null:
			selection = {"kind": kind, "index": i}
	elif selection.kind == kind and selection.index == i:
		selection = {}
	else:
		var err := state.move_unit(selection.kind, selection.index, kind, i)
		if err != "":
			ui.toast(err)
			audio.play("error")
			return
		selection = {}
		audio.play("place")
	_refresh()


# ---------- drag and drop ----------

func _on_bench_pressed(i: int) -> void:
	if phase == "prep":
		_click_slot("bench", i)


## Board slot under a drag: cards drop anywhere on the field, units need a slot.
func _field_accepts(data: Dictionary, pos: Vector2) -> bool:
	if phase != "prep":
		arena.set_hover(-1)
		return false
	var hit := arena.pick(pos)
	arena.set_hover(hit.get("index", -1))
	return data.type == "card" or not hit.is_empty()


func _on_field_drop(data: Dictionary, pos: Vector2) -> void:
	arena.set_hover(-1)
	var hit := arena.pick(pos)
	if data.type == "card":
		_play_card(data.index, hit.get("index", -1))
	elif not hit.is_empty():
		_move(data.kind, data.index, "board", hit.index)


func _on_roster_drop(data: Dictionary, i: int) -> void:
	if phase != "prep":
		return
	if data.type == "card":
		_play_card(data.index, -1)
	else:
		_move(data.kind, data.index, "bench", i)


func _move(from_kind: String, i: int, to_kind: String, j: int) -> void:
	selection = {}
	if from_kind == to_kind and i == j:
		_refresh()
		return
	var err := state.move_unit(from_kind, i, to_kind, j)
	if err != "":
		ui.toast(err)
		audio.play("error")
	else:
		audio.play("place")
	_refresh()


## Buys hand card i; a unit card dropped on a board slot goes straight there.
func _play_card(i: int, slot: int) -> void:
	if phase != "prep" or i < 0 or i >= state.hand.size():
		return
	var before := state.bench.duplicate()
	var is_unit := not CFG.is_spell(state.hand[i])
	_on_card(i)
	if not is_unit or slot < 0:
		return
	for k in state.bench.size():
		if before[k] == null and state.bench[k] != null:
			var err := state.move_unit("bench", k, "board", slot)
			if err != "":
				ui.toast(err + " · birlik yedeğe kondu")
			_refresh()
			return


func _on_card(i: int) -> void:
	if phase != "prep":
		return
	var r := state.buy(i)
	ui.toast(r.msg)
	audio.play(("merge" if r.get("merged", 0) else "card") if r.ok else "error")
	if r.ok:
		selection = {}
		if r.get("merged", 0):
			for j in FightState.BOARD_SIZE:
				var u = state.board[j]
				if u != null and u.star == r.merged and CFG.unit(u.id).display_name in r.msg:
					arena.puff(Arena.to_world(BattleSim.slot_pos(0, j)), Color("#d9b25f"))
		_refresh()


func _on_reroll() -> void:
	if phase != "prep":
		return
	if state.reroll():
		audio.play("reroll")
	else:
		ui.toast("Yeterli gold yok")
		audio.play("error")


func _on_cancel() -> void:
	selection = {}
	_refresh()


func _apply_quality() -> void:
	var s := GraphicsQuality.settings_for(quality)
	arena.apply_quality(s)
	GraphicsQuality.apply_viewport(get_viewport(), s)
	ui.set_quality(GraphicsQuality.NAMES[quality])


func _on_quality() -> void:
	quality = GraphicsQuality.next_level(quality)
	GraphicsQuality.save_level(quality)
	_apply_quality()
	audio.play("click")


func _on_speed(s: int) -> void:
	speed = s
	ui.set_speed(s)


func _on_sell() -> void:
	if selection.is_empty():
		return
	state.sell(selection.kind, selection.index)
	audio.play("sell")
	selection = {}
	_refresh()


# ---------- enemy turn and battle ----------

func _on_ready() -> void:
	if phase != "prep":
		return
	if state.on_board() == 0:
		ui.toast("Sahaya en az bir birlik koy")
		audio.play("error")
		return
	selection = {}
	state.begin_enemy_phase()
	enemy_preview = state.eboard.duplicate(true)
	var acts := state.enemy_turn()
	phase = "enemy"
	_refresh()
	await get_tree().create_timer(0.3).timeout
	for a in acts:
		enemy_preview = a.after
		ui.show_banner(a.text)
		audio.play("enemy_card")
		_rebuild_static()
		if a.slot >= 0:
			arena.puff(Arena.to_world(BattleSim.slot_pos(1, a.slot)), Color("#7fd65a"))
		await get_tree().create_timer(ENEMY_REVEAL_DELAY).timeout
	enemy_preview = null
	_refresh()
	await get_tree().create_timer(0.5).timeout
	_start_battle()


func _start_battle() -> void:
	phase = "battle"
	sim = BattleSim.new(state)
	_clear_views()
	for f in sim.fighters:
		views[f] = _add_view(f.data, f.star, f.side, f.pos, not f.spells.is_empty())
	arena.update_slots(false, false)
	ui.refresh(state, phase, selection)
	ui.show_banner(CFG.player_commander.passive_name + "!")
	audio.play("battle_start")
	audio.set_battle(true)


func _process(delta: float) -> void:
	if phase != "battle" or sim == null or sim.finished:
		return
	var dt := minf(delta, 0.05)
	for k in speed:
		if sim.finished:
			break
		sim.step(dt)
	_consume_events()
	_sync_battle()
	ui.set_timer(maxf(0.0, CFG.round_time - sim.time))
	if sim.finished:
		_on_battle_end()


func _body(f) -> Vector3:
	return Arena.to_world(f.pos) + Vector3(0.0, 1.1, 0.0)


func _consume_events() -> void:
	for e in sim.events:
		match e.type:
			"hit":
				audio.play("hit", 0.07)
				arena.float_text(_body(e.target) + Vector3(0, 0.3, 0), str(e.amount), Color("#ffb36b") if e.magic else Color.WHITE, 60 if e.magic else 48)
			"heal":
				audio.play("heal", 0.3)
				arena.float_text(_body(e.target) + Vector3(0, 0.3, 0), "+%d" % e.amount, Color("#8dffb0"), 50)
				arena.ring(Arena.to_world(e.target.pos), Color("#cfe0ff"), 0.8)
			"melee":
				if views.has(e.source):
					views[e.source].play_attack()
			"cast":
				if views.has(e.source):
					views[e.source].play_attack()
				audio.play("cast_" + e.spell.id)
				arena.float_text(_body(e.source) + Vector3(0, 0.6, 0), e.spell.display_name, Color("#ffe9a8"), 52)
				arena.ring(Arena.to_world(e.source.pos), Color("#ffb347"), 0.7)
				if e.spell.id == "buz":
					for f in sim.alive(1 - e.source.side):
						arena.ring(Arena.to_world(f.pos), Color("#9fe3ff"), 0.8)
			"blast":
				audio.play("blast", 0.1)
				arena.ring(Arena.to_world(e.target.pos), Color("#ff6a2a"), 1.6)
				arena.burst(Arena.to_world(e.target.pos), Color("#ff8a3d"))
			"gold":
				if e.side == 0:
					arena.float_text(_body(e.target) + Vector3(0, 1.0, 0), "+%d gold" % e.amount, Color("#f3d27a"), 46)
					audio.play("coin", 0.15)
					ui.add_gold_preview(e.amount)
			"die":
				audio.play("die_player" if e.target.side == 0 else "die_enemy", 0.2)
				arena.burst(Arena.to_world(e.target.pos), Color("#8a1c14") if e.target.side == 0 else Color("#cfc8b2"))
			"revive":
				audio.play("revive")
				arena.float_text(_body(e.target) + Vector3(0, 0.7, 0), CFG.enemy_commander.passive_name, Color("#9cff6a"), 56)
				arena.ring(Arena.to_world(e.target.pos), Color("#9cff6a"), 1.2)
			"sudden_death":
				ui.show_banner("Ani ölüm: hasar ×2")
				audio.play("sudden_death")
	sim.events.clear()


func _sync_battle() -> void:
	for f in views:
		var v: UnitView = views[f]
		var p: Vector2 = f.pos
		if f.lunge > 0.0:
			p.x += f.face * 12.0 * sin(f.lunge / 0.18 * PI)
		v.position = Arena.to_world(p)
		v.set_bars(f.hp / f.max_hp, f.mana / 100.0)
		if not f.dead:
			var aim: Vector2 = (f.target.pos - f.pos) if f.target != null and not f.target.dead else Vector2(f.face, 0.0)
			v.face_toward(Arena.to_world(f.pos + aim) - Arena.to_world(f.pos))
		v.set_state(f.face, f.flash > 0.0, f.slow > 0.0, f.dead_time, f.dead, get_process_delta_time() * speed)
	var live := {}
	for p in sim.projectiles:
		live[p] = true
		if not proj_views.has(p):
			proj_views[p] = _make_projectile(p.kind)
			if views.has(p.source):
				views[p.source].play_attack()
		proj_views[p].position = Arena.to_world(p.pos) + Vector3(0.0, 0.8, 0.0)
	for p in proj_views.keys():
		if not live.has(p):
			proj_views[p].queue_free()
			proj_views.erase(p)


func _make_projectile(kind: String) -> Node3D:
	var col: Color = {"arrow": Color("#e8dcc0"), "bolt": Color("#ff9a4a"), "moon": Color("#cfe0ff"),
		"soul": Color("#9cff6a"), "fire": Color("#ff6a2a")}.get(kind, Color.WHITE)
	var n := Node3D.new()
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	var r := 0.18 if kind == "fire" else 0.07
	sm.radius = r
	sm.height = r * 2.0
	mi.mesh = sm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 4.0
	mi.material_override = m
	n.add_child(mi)
	if kind != "arrow":
		var l := OmniLight3D.new()
		l.light_color = col
		l.light_energy = 1.5 if kind == "fire" else 0.6
		l.omni_range = 2.5
		n.add_child(l)
	add_child(n)
	return n


func _on_battle_end() -> void:
	phase = "result"
	state.apply_battle_result(sim.result)
	audio.set_battle(false)
	audio.play("round_win" if sim.result.winner == 0 else ("round_lose" if sim.result.winner == 1 else "click"))
	ui.refresh(state, phase, selection)
	await get_tree().create_timer(1.1).timeout
	var res := state.last_result
	var title := "Turu kazandın" if res.winner == 0 else ("Turu kaybettin" if res.winner == 1 else "Tur berabere")
	var who := CFG.enemy_commander.display_name if res.winner == 0 else CFG.player_commander.display_name
	var text := "İki taraf da can kaybetmedi." if res.winner < 0 else "%s %d can kaybetti (%d + sağ kalan birlikler)." % [who, res.dmg, CFG.base_round_damage]
	if res.timeout and res.winner >= 0:
		text = "Süre doldu, sağ kalan birlik sayısı belirledi. " + text
	var button := "Tur %d'e geç" % (state.round_no + 1)
	if state.over != "":
		title = {"win": "Zafer!", "lose": "Yenildin", "draw": "Berabere"}[state.over]
		text += " Fight %d turda bitti. Son can: sen %d, rakip %d." % [state.round_no, state.hp, state.ehp]
		button = "Yeni fight"
	ui.show_result(title, text, button)
	if autoplay:
		await get_tree().create_timer(1.5).timeout
		_on_next()


func _on_next() -> void:
	ui.hide_result()
	sim = null
	_clear_views()
	phase = "prep"
	if state.over != "":
		state.new_game()
	else:
		state.start_round()
	ui.show_banner("Tur %d · Hazırlık" % state.round_no)
	if autoplay:
		_autoplay_prep()


func _autoplay_prep() -> void:
	await get_tree().create_timer(0.8).timeout
	AutoPlayer.prep(state)
	await get_tree().create_timer(0.6).timeout
	_on_ready()
