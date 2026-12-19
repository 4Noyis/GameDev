class_name FightUI
extends CanvasLayer
## Full-screen HUD floating over the battlefield: commanders on top, the hand
## as a fan of cards at the bottom, the bench as a portrait column on the left,
## gold and reroll bottom-left, ready and speed
## bottom-right, spellbook on the right. Emits intent signals only.

signal card_pressed(index: int)
signal ready_pressed
signal reroll_pressed
signal sell_pressed
signal cancel_pressed
signal speed_changed(value: int)
signal next_pressed
signal quality_pressed
signal bench_pressed(index: int)
signal roster_dropped(data: Dictionary, index: int)

const INK := Color("#efe4d6")
const MUTE := Color("#a89a8e")
const EMBER := Color("#b8381f")
const GOLD := Color("#d9b25f")
const COIN := Color("#e8c25a")
const PANEL := Color(0.05, 0.035, 0.04, 0.86)

var icon_provider: Callable
var _cfg: FightConfig
var _round: Label
var _phase: Label
var _bars: Array = []
var _hp_labels: Array = []
var _gold_gem: Label
var _gold_text: Label
var _roster: RosterView
var field: FieldDrop
var _syn: Label
var _hand: HandView
var _hint: Label
var _sel_panel: PanelContainer
var _sel: Label
var _sell: Button
var _book: RichTextLabel
var _book_panel: PanelContainer
var _reroll: Button
var _ready: Button
var _speed_box: HBoxContainer
var _quality: Button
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
	_cfg = cfg
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	root.add_child(_vignette())
	# Drop target for the battlefield; stays under every other HUD element.
	field = FieldDrop.new()
	root.add_child(field)

	# top: commanders and round
	var top := HBoxContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 20
	top.offset_right = -20
	top.offset_top = 14
	top.add_theme_constant_override("separation", 24)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top)
	top.add_child(_commander(cfg.player_commander, player_portrait, false, cfg.start_hp))
	var mid := VBoxContainer.new()
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	mid.custom_minimum_size.x = 220
	_round = _title("Tur 1/5", 40, INK)
	_round.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_phase = _label("Hazırlık", 20, MUTE)
	_phase.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mid.add_child(_round)
	mid.add_child(_phase)
	_quality = _button("Grafik: Yüksek", func(): quality_pressed.emit())
	_quality.custom_minimum_size = Vector2(0, 34)
	_quality.add_theme_font_size_override("font_size", 15)
	_quality.tooltip_text = "Grafik kalitesi: Yüksek, Orta, Düşük"
	_quality.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	mid.add_child(_quality)
	top.add_child(mid)
	top.add_child(_commander(cfg.enemy_commander, enemy_portrait, true, cfg.start_hp))

	_syn = _label("", 18, GOLD)
	_syn.position = Vector2(24, 150)
	_shadow(_syn)
	root.add_child(_syn)

	# bench: portrait column, left edge
	_roster = RosterView.new()
	_roster.position = Vector2(24, 262)
	_roster.build(FightState.BENCH_SIZE)
	_roster.slot_pressed.connect(func(i): bench_pressed.emit(i))
	_roster.dropped.connect(func(d, i): roster_dropped.emit(d, i))
	root.add_child(_roster)

	# spellbook, right edge
	_book_panel = PanelContainer.new()
	_book_panel.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_book_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_book_panel.offset_right = -20
	_book_panel.offset_top = -170
	_book_panel.custom_minimum_size = Vector2(300, 0)
	_book_panel.add_theme_stylebox_override("panel", _box(PANEL, 8, Color("#3a2a26"), 12))
	_book = RichTextLabel.new()
	_book.bbcode_enabled = true
	_book.fit_content = true
	_book.add_theme_font_size_override("normal_font_size", 16)
	_book.add_theme_color_override("default_color", INK)
	_book.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_book_panel.add_child(_book)
	root.add_child(_book_panel)

	# hand
	_hand = HandView.new()
	_hand.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hand.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hand.offset_left = -560
	_hand.offset_right = 560
	_hand.offset_top = -335
	_hand.offset_bottom = -12
	_hand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hand.card_pressed.connect(func(i): card_pressed.emit(i))
	root.add_child(_hand)
	_hint = _label("", 17, MUTE)
	_hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hint.offset_top = -372
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_shadow(_hint)
	root.add_child(_hint)

	# bottom-left: gold and reroll
	var left := VBoxContainer.new()
	left.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	left.grow_vertical = Control.GROW_DIRECTION_BEGIN
	left.offset_left = 28
	left.offset_bottom = -24
	left.add_theme_constant_override("separation", 10)
	root.add_child(left)
	_reroll = _button("Yenile (1)", func(): reroll_pressed.emit())
	left.add_child(_reroll)
	var gold_row := HBoxContainer.new()
	gold_row.add_theme_constant_override("separation", 12)
	var gem := PanelContainer.new()
	gem.custom_minimum_size = Vector2(84, 84)
	var gs := _box(Color("#6b4a12"), 42, Color("#f3d27a"))
	gs.set_border_width_all(4)
	gem.add_theme_stylebox_override("panel", gs)
	_gold_gem = _label("3", 40, Color.WHITE)
	_gold_gem.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_gold_gem.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_gold_gem.add_theme_constant_override("outline_size", 6)
	_gold_gem.add_theme_color_override("font_outline_color", Color(0.2, 0.1, 0.0, 0.9))
	gem.add_child(_gold_gem)
	gold_row.add_child(gem)
	_gold_text = _label("", 18, COIN)
	_gold_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_shadow(_gold_text)
	gold_row.add_child(_gold_text)
	left.add_child(gold_row)

	# selected unit, right of the bench column
	_sel_panel = PanelContainer.new()
	_sel_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_sel_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_sel_panel.offset_left = 236
	_sel_panel.offset_bottom = -200
	_sel_panel.custom_minimum_size = Vector2(320, 0)
	_sel_panel.add_theme_stylebox_override("panel", _box(PANEL, 8, EMBER, 12))
	var sv := VBoxContainer.new()
	_sel = _label("", 17, INK)
	_sel.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sv.add_child(_sel)
	var sh := HBoxContainer.new()
	_sell = _button("Sat", func(): sell_pressed.emit())
	sh.add_child(_sell)
	sh.add_child(_button("Vazgeç", func(): cancel_pressed.emit()))
	sv.add_child(sh)
	_sel_panel.add_child(sv)
	root.add_child(_sel_panel)

	# bottom-right: ready and speed
	var right := VBoxContainer.new()
	right.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	right.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	right.grow_vertical = Control.GROW_DIRECTION_BEGIN
	right.offset_right = -28
	right.offset_bottom = -28
	right.alignment = BoxContainer.ALIGNMENT_END
	root.add_child(right)
	_speed_box = HBoxContainer.new()
	_timer = _label("30 sn", 26, INK)
	_timer.custom_minimum_size.x = 96
	_shadow(_timer)
	_speed_box.add_child(_timer)
	for s in [1, 2, 4]:
		var b := _button("%d×" % s, func(): speed_changed.emit(s))
		b.toggle_mode = true
		b.button_pressed = s == 1
		b.set_meta("speed", s)
		_speed_box.add_child(b)
	right.add_child(_speed_box)
	_ready = _button("Hazırım", func(): ready_pressed.emit(), EMBER)
	_ready.custom_minimum_size = Vector2(200, 72)
	_ready.add_theme_font_size_override("font_size", 28)
	right.add_child(_ready)

	# banner, toast, result
	_banner = _title("", 46, INK)
	_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_banner.offset_top = 175
	_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.add_theme_constant_override("outline_size", 14)
	_banner.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_banner.modulate.a = 0.0
	root.add_child(_banner)
	_toast = _label("", 22, INK)
	_toast.set_anchors_preset(Control.PRESET_CENTER)
	_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast.offset_top = 80
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.add_theme_constant_override("outline_size", 10)
	_toast.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_toast.modulate.a = 0.0
	root.add_child(_toast)

	_result = PanelContainer.new()
	_result.set_anchors_preset(Control.PRESET_CENTER)
	_result.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_result.grow_vertical = Control.GROW_DIRECTION_BOTH
	_result.custom_minimum_size = Vector2(560, 0)
	var panel_tex := StyleBoxTexture.new()
	panel_tex.texture = load("res://art/ui/modal_panel/panel.png")
	panel_tex.set_texture_margin_all(16.0)
	panel_tex.set_content_margin_all(40.0)
	_result.add_theme_stylebox_override("panel", panel_tex)
	var rc := VBoxContainer.new()
	rc.add_theme_constant_override("separation", 14)
	_result.add_child(rc)
	_result_title = _title("", 48, INK)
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
	vec2 p = UV - vec2(0.5, 0.45);
	float v = smoothstep(0.34, 0.9, length(p * vec2(1.0, 1.2)));
	COLOR = vec4(0.0, 0.0, 0.0, v * 0.85);
}"""
	var m := ShaderMaterial.new()
	m.shader = sh
	r.material = m
	return r


func _commander(c: CommanderData, portrait: Texture2D, enemy: bool, max_hp: int) -> PanelContainer:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", _box(PANEL, 8, Color("#3a2a26"), 10))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	p.add_child(h)
	var img := TextureRect.new()
	img.texture = portrait
	img.custom_minimum_size = Vector2(76, 76)
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	img.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if portrait.get_width() >= 128 else CanvasItem.TEXTURE_FILTER_NEAREST
	img.flip_h = enemy
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var name_l := _title(c.display_name, 24, INK)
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


static var _title_font: FontVariation


## Cinzel for titles, names and buttons; the default font catches glyphs it lacks (★).
static func title_font() -> FontVariation:
	if _title_font == null:
		_title_font = FontVariation.new()
		_title_font.base_font = load("res://art/fonts/cinzel/Cinzel-Variable.ttf")
		_title_font.variation_opentype = {"wght": 700}
		_title_font.fallbacks = [ThemeDB.fallback_font]
	return _title_font


func _title(text: String, size: int, color: Color) -> Label:
	var l := _label(text, size, color)
	l.add_theme_font_override("font", title_font())
	return l


func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _shadow(l: Label) -> void:
	l.add_theme_constant_override("outline_size", 8)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))


func _box(bg: Color, radius: int, border := Color(0, 0, 0, 0), pad := 6) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	if border.a > 0.0:
		s.set_border_width_all(1)
		s.border_color = border
	s.set_content_margin_all(pad)
	return s


func _button(text: String, cb: Callable, accent := Color(0, 0, 0, 0)) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 48)
	b.add_theme_font_size_override("font_size", 20)
	b.add_theme_font_override("font", title_font())
	var base := accent if accent.a > 0.0 else Color("#241a1c")
	b.add_theme_stylebox_override("normal", _box(base, 6, Color("#4a3832"), 12))
	b.add_theme_stylebox_override("hover", _box(base.lightened(0.12), 6, GOLD, 12))
	b.add_theme_stylebox_override("pressed", _box(base.darkened(0.2), 6, GOLD, 12))
	b.add_theme_stylebox_override("disabled", _box(Color("#161012"), 6, Color("#2a2022"), 12))
	b.add_theme_color_override("font_color", INK)
	b.pressed.connect(cb)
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
	_gold_gem.text = str(state.gold)
	_gold_text.text = "gold\n+%d / tur" % state.round_income()
	var rc := state.race_counts(state.board)
	var syn: Array = []
	for r in rc:
		syn.append("%s %d · %s" % [FightConfig.race_name(r), rc[r], cfg.race_bonus_text(r, rc[r])])
	_syn.text = "\n".join(syn)
	_reroll.visible = prep or phase == "enemy"
	_reroll.disabled = not prep or state.gold < cfg.reroll_cost
	_reroll.text = "Yenile (%d gold)" % cfg.reroll_cost
	_ready.visible = prep or phase == "enemy"
	_ready.disabled = not prep
	_speed_box.visible = phase == "battle"
	_hand.show_hand(cfg, state, icon_provider, prep)
	var bench_sel: int = selection.index if selection.get("kind", "") == "bench" else -1
	_roster.show_units(cfg, state.bench, icon_provider, bench_sel, prep)

	var su = null
	if not selection.is_empty():
		su = (state.bench if selection.kind == "bench" else state.board)[selection.index]
	_sel_panel.visible = su != null and prep
	if su != null:
		var d := cfg.unit(su.id)
		var m: float = cfg.star_mult[su.star - 1]
		_sel.text = "%s %s\n%s · %s\nCan %d · Saldırı %d" % [d.display_name, "★".repeat(su.star), FightConfig.race_name(d.race),
			FightConfig.class_name_tr(d.unit_class), roundi(d.hp * m), roundi(d.atk * m)]
		_sell.text = "Sat (+%d gold)" % (d.cost * int(pow(3, su.star - 1)))
	if not prep:
		_hint.text = ""
	elif su != null:
		_hint.text = "Sahadaki ya da yedekteki bir yuvaya tıkla"
	elif state.bench.any(func(u): return u != null):
		_hint.text = "Kartı sahaya sürükle · Soldaki birliği sahaya sürükle"
	else:
		_hint.text = "Kartı sahaya sürükle ya da tıkla"

	var book := "[color=#a89a8e]Büyü kitabı[/color]\n"
	if state.spells.is_empty():
		book += "[color=#a89a8e]Henüz büyü yok.[/color]"
	for s in state.spells:
		var sp := cfg.spell(s.id)
		var ok := state.has_class(sp.unit_class)
		book += "%s %s\n[color=%s]%s[/color]\n" % [sp.display_name, "★".repeat(s.star), "#6fbf7a" if ok else "#d9b25f",
			"Hazır" if ok else "Bekliyor: sahada %s gerek" % FightConfig.class_name_tr(sp.unit_class)]
	_book.text = book.strip_edges()


## Kill gold earned mid-battle: bumps the counter before the round settles.
func add_gold_preview(amount: int) -> void:
	_gold_gem.text = str(int(_gold_gem.text) + amount)
	_gold_gem.pivot_offset = _gold_gem.size / 2.0
	var t := create_tween()
	t.tween_property(_gold_gem, "scale", Vector2(1.3, 1.3), 0.08)
	t.tween_property(_gold_gem, "scale", Vector2.ONE, 0.15)


func set_quality(level_name: String) -> void:
	_quality.text = "Grafik: %s" % level_name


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
