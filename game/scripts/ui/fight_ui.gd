class_name FightUI
extends CanvasLayer
## HUD for one fight, built in code: commanders, round, hand/market, bench,
## spellbook, buttons, banner, toast and result panel. Emits intent signals only.

signal card_pressed(index: int)
signal bench_pressed(index: int)
signal ready_pressed
signal reroll_pressed
signal sell_pressed
signal cancel_pressed
signal speed_changed(value: int)
signal next_pressed

const INK := Color("#efe4d6")
const MUTE := Color("#9c8f86")
const EMBER := Color("#c8402a")
const GOLD := Color("#d9b25f")
const MANA := Color("#4f9fe0")
const PANEL := Color(0.06, 0.045, 0.05, 0.92)

var icon_provider: Callable
var _round: Label
var _phase: Label
var _bars: Array = []
var _hp_labels: Array = []
var _mana: Label
var _syn: Label
var _hand: HBoxContainer
var _bench: HBoxContainer
var _sel: Label
var _sell: Button
var _cancel: Button
var _book: RichTextLabel
var _reroll: Button
var _ready: Button
var _speed_box: HBoxContainer
var _timer: Label
var _banner: Label
var _toast: Label
var _result: PanelContainer
var _result_title: Label
var _result_text: Label
var _next: Button
var _banner_tween: Tween
var _toast_tween: Tween


func setup(cfg: FightConfig, player_portrait: Texture2D, enemy_portrait: Texture2D) -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	root.add_child(_vignette())

	# top: commanders and round
	var top := HBoxContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 24
	top.offset_right = -24
	top.offset_top = 16
	top.add_theme_constant_override("separation", 24)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top)
	top.add_child(_commander(cfg.player_commander, player_portrait, false, cfg.start_hp))
	var mid := VBoxContainer.new()
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	_round = _label("Tur 1/5", 40, INK)
	_round.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_phase = _label("Hazırlık", 20, MUTE)
	_phase.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mid.add_child(_round)
	mid.add_child(_phase)
	top.add_child(mid)
	top.add_child(_commander(cfg.enemy_commander, enemy_portrait, true, cfg.start_hp))

	# banner and toast
	_banner = _label("", 44, INK)
	_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_banner.offset_top = 170
	_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.add_theme_constant_override("outline_size", 12)
	_banner.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_banner.modulate.a = 0.0
	root.add_child(_banner)
	_toast = _label("", 22, INK)
	_toast.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_toast.offset_top = -380
	_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast.add_theme_constant_override("outline_size", 10)
	_toast.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_toast.modulate.a = 0.0
	root.add_child(_toast)

	# bottom panel
	var bottom := PanelContainer.new()
	bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_top = -340
	bottom.add_theme_stylebox_override("panel", _box(PANEL, 0, Color("#3a2a26")))
	root.add_child(bottom)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	bottom.add_child(margin)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	margin.add_child(col)

	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 14)
	col.add_child(row1)
	_mana = _label("", 24, MANA)
	row1.add_child(_mana)
	_syn = _label("", 18, GOLD)
	_syn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row1.add_child(_syn)
	_reroll = _button("Yenile (1 mana)", func(): reroll_pressed.emit())
	row1.add_child(_reroll)
	_ready = _button("Hazırım", func(): ready_pressed.emit(), EMBER)
	row1.add_child(_ready)
	_speed_box = HBoxContainer.new()
	_timer = _label("30 sn", 22, INK)
	_timer.custom_minimum_size.x = 80
	_speed_box.add_child(_timer)
	for s in [1, 2, 4]:
		var b := _button("%d×" % s, func(): speed_changed.emit(s))
		b.toggle_mode = true
		b.button_pressed = s == 1
		b.set_meta("speed", s)
		_speed_box.add_child(b)
	row1.add_child(_speed_box)

	_hand = HBoxContainer.new()
	_hand.add_theme_constant_override("separation", 10)
	_hand.custom_minimum_size.y = 128
	col.add_child(_hand)

	var row3 := HBoxContainer.new()
	row3.add_theme_constant_override("separation", 16)
	col.add_child(row3)
	_bench = HBoxContainer.new()
	_bench.add_theme_constant_override("separation", 8)
	row3.add_child(_bench)
	var selcol := VBoxContainer.new()
	selcol.custom_minimum_size.x = 330
	_sel = _label("", 17, MUTE)
	_sel.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	selcol.add_child(_sel)
	var selrow := HBoxContainer.new()
	_sell = _button("Sat", func(): sell_pressed.emit())
	_cancel = _button("Vazgeç", func(): cancel_pressed.emit())
	selrow.add_child(_sell)
	selrow.add_child(_cancel)
	selcol.add_child(selrow)
	row3.add_child(selcol)
	_book = RichTextLabel.new()
	_book.bbcode_enabled = true
	_book.fit_content = true
	_book.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_book.add_theme_font_size_override("normal_font_size", 17)
	_book.add_theme_color_override("default_color", INK)
	row3.add_child(_book)

	# result panel
	_result = PanelContainer.new()
	_result.set_anchors_preset(Control.PRESET_CENTER)
	_result.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_result.grow_vertical = Control.GROW_DIRECTION_BOTH
	_result.custom_minimum_size = Vector2(560, 0)
	_result.add_theme_stylebox_override("panel", _box(Color(0.07, 0.05, 0.06, 0.96), 10, EMBER))
	var rm := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		rm.add_theme_constant_override("margin_" + side, 28)
	_result.add_child(rm)
	var rc := VBoxContainer.new()
	rc.add_theme_constant_override("separation", 14)
	rm.add_child(rc)
	_result_title = _label("", 48, INK)
	_result_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_text = _label("", 20, MUTE)
	_result_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_result_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_next = _button("", func(): next_pressed.emit(), EMBER)
	rc.add_child(_result_title)
	rc.add_child(_result_text)
	rc.add_child(_next)
	_result.visible = false
	root.add_child(_result)


func _vignette() -> ColorRect:
	var r := ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
void fragment() {
	vec2 p = UV - vec2(0.5, 0.42);
	float v = smoothstep(0.32, 0.85, length(p * vec2(1.0, 1.25)));
	COLOR = vec4(0.0, 0.0, 0.0, v * 0.82);
}"""
	var m := ShaderMaterial.new()
	m.shader = sh
	r.material = m
	return r


func _commander(c: CommanderData, portrait: Texture2D, enemy: bool, max_hp: int) -> PanelContainer:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", _box(PANEL, 8, Color("#3a2a26")))
	var m := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 10)
	p.add_child(m)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	m.add_child(h)
	var img := TextureRect.new()
	img.texture = portrait
	img.custom_minimum_size = Vector2(80, 80)
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	img.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	img.flip_h = enemy
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var name_l := _label(c.display_name, 24, INK)
	var bar := ProgressBar.new()
	bar.max_value = max_hp
	bar.value = max_hp
	bar.show_percentage = false
	bar.custom_minimum_size.y = 16
	bar.fill_mode = ProgressBar.FILL_END_TO_BEGIN if enemy else ProgressBar.FILL_BEGIN_TO_END
	bar.add_theme_stylebox_override("background", _box(Color("#140c0e"), 4))
	bar.add_theme_stylebox_override("fill", _box(Color("#a8231b") if enemy else Color("#4f9a5a"), 4))
	var hp_l := _label("", 17, MUTE)
	var pas := _label("%s: %s" % [c.passive_name, c.passive_text], 15, MUTE)
	pas.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if enemy:
		for l in [name_l, hp_l, pas]:
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.add_child(name_l)
	v.add_child(bar)
	v.add_child(hp_l)
	v.add_child(pas)
	_bars.append(bar)
	_hp_labels.append(hp_l)
	if enemy:
		h.add_child(v)
		h.add_child(img)
	else:
		h.add_child(img)
		h.add_child(v)
	return p


func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _box(bg: Color, radius: int, border := Color(0, 0, 0, 0)) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	if border.a > 0.0:
		s.set_border_width_all(1)
		s.border_color = border
	s.content_margin_left = 6
	s.content_margin_right = 6
	return s


func _button(text: String, cb: Callable, accent := Color(0, 0, 0, 0)) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 48)
	b.add_theme_font_size_override("font_size", 20)
	var base := accent if accent.a > 0.0 else Color("#241a1c")
	b.add_theme_stylebox_override("normal", _box(base, 6, Color("#4a3832")))
	b.add_theme_stylebox_override("hover", _box(base.lightened(0.12), 6, GOLD))
	b.add_theme_stylebox_override("pressed", _box(base.darkened(0.2), 6, GOLD))
	b.add_theme_stylebox_override("disabled", _box(Color("#161012"), 6, Color("#2a2022")))
	b.add_theme_color_override("font_color", INK)
	b.pressed.connect(cb)
	return b


func _card(cfg: FightConfig, state: FightState, id: String, i: int, active: bool) -> Button:
	var sp := cfg.is_spell(id)
	var b := Button.new()
	b.custom_minimum_size = Vector2(250, 124)
	b.icon = icon_provider.call(id)
	b.expand_icon = false
	b.add_theme_constant_override("icon_max_width", 64)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	b.add_theme_font_size_override("font_size", 16)
	b.add_theme_color_override("font_color", INK)
	b.add_theme_color_override("font_disabled_color", MUTE)
	var cost := cfg.cost_of(id)
	var lines: Array = []
	if sp:
		var s := cfg.spell(id)
		lines = ["[%d] %s" % [cost, s.display_name], "Büyü · " + FightConfig.class_name_tr(s.unit_class),
			s.description.replace("{v}", str(int(s.values[0])))]
		if not state.has_class(s.unit_class):
			lines.append("Sahada %s yok: kitapta bekler" % FightConfig.class_name_tr(s.unit_class))
	else:
		var u := cfg.unit(id)
		lines = ["[%d] %s" % [cost, u.display_name], "%s · %s" % [FightConfig.race_name(u.race), FightConfig.class_name_tr(u.unit_class)],
			"Can %d · Saldırı %d%s" % [u.hp, u.atk, " · Menzilli" if u.attack_range > 1.0 else ""]]
		var own := state.copies(state.board, state.bench, id, 1)
		if own > 0:
			lines.append("3. kopya: ★2!" if own >= 2 else "Sende %d/3" % own)
	b.text = "\n".join(lines)
	var bg := Color("#1b1d2a") if sp else Color("#241a1c")
	b.add_theme_stylebox_override("normal", _box(bg, 8, Color("#4a3832")))
	b.add_theme_stylebox_override("hover", _box(bg.lightened(0.1), 8, GOLD))
	b.add_theme_stylebox_override("disabled", _box(bg.darkened(0.4), 8, Color("#2a2022")))
	b.disabled = not active or state.mana < cost
	b.pressed.connect(func(): card_pressed.emit(i))
	return b


func refresh(state: FightState, phase: String, selection: Dictionary) -> void:
	var cfg := state.cfg
	_round.text = "Tur %d/%d" % [state.round_no, cfg.max_rounds]
	_phase.text = {"prep": "Hazırlık", "enemy": "Rakip kart oynuyor", "battle": "Savaş", "result": "Tur bitti"}.get(phase, "")
	var hps := [state.hp, state.ehp]
	for k in 2:
		_bars[k].value = hps[k]
		_hp_labels[k].text = "%d / %d can" % [hps[k], cfg.start_hp]
	var prep := phase == "prep"
	_mana.text = "Mana %d / %d" % [state.mana, state.round_mana()]
	var rc := state.race_counts(state.board)
	var syn: Array = []
	for r in rc:
		syn.append("%s %d · %s" % [FightConfig.race_name(r), rc[r], cfg.race_bonus_text(r, rc[r])])
	_syn.text = "   ".join(syn)
	_reroll.visible = prep or phase == "enemy"
	_ready.visible = _reroll.visible
	_reroll.disabled = not prep or state.mana < cfg.reroll_cost
	_reroll.text = "Yenile (%d mana)" % cfg.reroll_cost
	_ready.disabled = not prep
	_speed_box.visible = phase == "battle"

	for c in _hand.get_children():
		c.queue_free()
	for i in state.hand.size():
		_hand.add_child(_card(cfg, state, state.hand[i], i, prep))
	if state.hand.is_empty():
		_hand.add_child(_label("Elde kart kalmadı. Yenile ile yeni el çekebilirsin." if prep else "Yeni el bir sonraki turun başında gelir.", 18, MUTE))

	for c in _bench.get_children():
		c.queue_free()
	for i in state.bench.size():
		var u = state.bench[i]
		var b := Button.new()
		b.custom_minimum_size = Vector2(96, 96)
		b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		b.add_theme_font_size_override("font_size", 15)
		var picked: bool = selection.get("kind", "") == "bench" and selection.get("index", -1) == i
		b.add_theme_stylebox_override("normal", _box(Color("#1a1315"), 8, EMBER if picked else Color("#3a2a26")))
		b.add_theme_stylebox_override("hover", _box(Color("#241a1c"), 8, GOLD))
		if u != null:
			b.icon = icon_provider.call(u.id)
			b.expand_icon = true
			b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
			b.text = "★".repeat(u.star)
			b.add_theme_color_override("font_color", GOLD)
		else:
			b.text = "boş"
			b.add_theme_color_override("font_color", MUTE)
		b.disabled = not prep
		b.pressed.connect(func(): bench_pressed.emit(i))
		_bench.add_child(b)

	var su = null
	if not selection.is_empty():
		su = (state.bench if selection.kind == "bench" else state.board)[selection.index]
	if su != null:
		var d := cfg.unit(su.id)
		var m: float = cfg.star_mult[su.star - 1]
		_sel.text = "%s %s\n%s · %s · Can %d · Saldırı %d" % [d.display_name, "★".repeat(su.star), FightConfig.race_name(d.race),
			FightConfig.class_name_tr(d.unit_class), roundi(d.hp * m), roundi(d.atk * m)]
		_sell.text = "Sat (+%d mana)" % (d.cost * int(pow(3, su.star - 1)))
	else:
		_sel.text = "Yedekteki bir birliği seç, sonra savaş alanında soldaki bir yuvaya tıkla." if prep else ""
	_sell.visible = su != null
	_cancel.visible = su != null

	var book := "[color=#9c8f86]Büyü kitabı[/color]\n"
	if state.spells.is_empty():
		book += "[color=#9c8f86]Henüz büyü yok. Büyü kartları burada birikir.[/color]"
	for s in state.spells:
		var sp := cfg.spell(s.id)
		var ok := state.has_class(sp.unit_class)
		book += "%s %s  [color=%s]%s[/color]\n" % [sp.display_name, "★".repeat(s.star), "#6fbf7a" if ok else "#d9b25f",
			"Hazır" if ok else "Bekliyor: sahada %s gerek" % FightConfig.class_name_tr(sp.unit_class)]
	_book.text = book


func set_speed(s: int) -> void:
	for b in _speed_box.get_children():
		if b is Button:
			b.button_pressed = b.get_meta("speed") == s


func set_timer(left: float) -> void:
	_timer.text = "%d sn" % ceili(left)


func show_banner(text: String) -> void:
	_banner.text = text
	if _banner_tween:
		_banner_tween.kill()
	_banner.modulate.a = 0.0
	_banner_tween = create_tween()
	_banner_tween.tween_property(_banner, "modulate:a", 1.0, 0.18)
	_banner_tween.tween_interval(1.1)
	_banner_tween.tween_property(_banner, "modulate:a", 0.0, 0.4)


func toast(text: String) -> void:
	if text == "":
		return
	_toast.text = text
	if _toast_tween:
		_toast_tween.kill()
	_toast.modulate.a = 1.0
	_toast_tween = create_tween()
	_toast_tween.tween_interval(1.6)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.3)


func show_result(title: String, text: String, button: String) -> void:
	_result_title.text = title
	_result_text.text = text
	_next.text = button
	_result.visible = true
	_next.grab_focus()


func hide_result() -> void:
	_result.visible = false
