class_name CardView
extends Control
## One playing card in the hand: cost gem, art window, name plate, type line,
## attack/health gems for units or rules text for spells. Lifts on hover.

signal pressed

const SIZE := Vector2(184, 258)
const INK := Color("#efe4d6")
const MUTE := Color("#b3a698")

var id := ""
var enabled := true
## Data handed to drop targets when the card is dragged ({type: "card", index}).
var drag_payload: Dictionary = {}
var _art_tex: Texture2D
var base_position := Vector2.ZERO
var base_rotation := 0.0
var _tween: Tween


func setup(cfg: FightConfig, state: FightState, card_id: String, art: Texture2D, can_play: bool) -> void:
	id = card_id
	_art_tex = art
	enabled = can_play
	custom_minimum_size = SIZE
	size = SIZE
	pivot_offset = Vector2(SIZE.x / 2.0, SIZE.y)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var spell := cfg.is_spell(id)

	var frame_col := Color("#1c2236") if spell else Color("#2a1c17")
	var border := Color("#6f7fb8") if spell else Color("#b08a4a")
	var frame := Panel.new()
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = frame_col
	sb.set_corner_radius_all(14)
	sb.set_border_width_all(4)
	sb.border_color = border
	sb.shadow_color = Color(0, 0, 0, 0.6)
	sb.shadow_size = 10
	sb.shadow_offset = Vector2(0, 6)
	frame.add_theme_stylebox_override("panel", sb)
	add_child(frame)

	# art window
	var art_bg := Panel.new()
	art_bg.position = Vector2(14, 14)
	art_bg.size = Vector2(SIZE.x - 28, 112)
	art_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ab := StyleBoxFlat.new()
	ab.bg_color = Color("#0d0a0c")
	ab.set_corner_radius_all(8)
	ab.set_border_width_all(2)
	ab.border_color = border.darkened(0.35)
	art_bg.add_theme_stylebox_override("panel", ab)
	add_child(art_bg)
	# Clip box so painted art can cover the window without spilling over the card.
	var clip := Control.new()
	clip.position = art_bg.position + Vector2(4, 4)
	clip.size = art_bg.size - Vector2(8, 8)
	clip.clip_contents = true
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(clip)
	var tex := TextureRect.new()
	tex.texture = art
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	var painted := art != null and art.get_width() >= 128
	tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED if painted else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tex.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if painted else CanvasItem.TEXTURE_FILTER_NEAREST
	tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip.add_child(tex)
	tex.size = clip.size

	# name plate
	var plate := Panel.new()
	plate.position = Vector2(8, 120)
	plate.size = Vector2(SIZE.x - 16, 34)
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pb := StyleBoxFlat.new()
	pb.bg_color = border.darkened(0.45)
	pb.set_corner_radius_all(6)
	pb.set_border_width_all(2)
	pb.border_color = border
	plate.add_theme_stylebox_override("panel", pb)
	add_child(plate)
	var title := _label(cfg.card_name(id), 17, INK, plate.position, plate.size)
	title.add_theme_font_override("font", FightUI.title_font())
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.clip_text = true

	var type_text := ""
	var body := ""
	if spell:
		var s := cfg.spell(id)
		type_text = "Büyü · " + FightConfig.class_name_tr(s.unit_class)
		body = s.description.replace("{v}", str(int(s.values[0])))
		if not state.has_class(s.unit_class):
			body += "\n(%s yok: kitapta bekler)" % FightConfig.class_name_tr(s.unit_class)
	else:
		var u := cfg.unit(id)
		type_text = "%s · %s" % [FightConfig.race_name(u.race), FightConfig.class_name_tr(u.unit_class)]
		body = "Menzilli" if u.attack_range > 1.0 else "Yakın dövüş"
	var tl := _label(type_text, 14, MUTE, Vector2(10, 156), Vector2(SIZE.x - 20, 20))
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var bl := _label(body, 13 if spell else 14, INK, Vector2(14, 176), Vector2(SIZE.x - 28, 30))
	bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bl.size = Vector2(SIZE.x - 28, 72 if spell else 30)

	# cost gem
	var cost := cfg.cost_of(id)
	var affordable := state.gold >= cost
	_gem(Vector2(-6, -6), 22.0, Color("#a8781e") if affordable else Color("#6b2a24"), str(cost), 22)

	if not spell:
		var u2 := cfg.unit(id)
		_gem(Vector2(8, SIZE.y - 50), 20.0, Color("#b8862a"), str(int(u2.atk)), 17)
		_gem(Vector2(SIZE.x - 48, SIZE.y - 50), 20.0, Color("#9a2a22"), str(int(u2.hp)), 15)
		var own := state.copies(state.board, state.bench, id, 1)
		if own > 0:
			var badge := _label("★2!" if own >= 2 else "%d/3" % own, 15, Color("#1a0d08"), Vector2(SIZE.x - 56, 8), Vector2(48, 22))
			badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			var bgp := Panel.new()
			bgp.position = badge.position
			bgp.size = badge.size
			bgp.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var bb := StyleBoxFlat.new()
			bb.bg_color = Color("#d9b25f")
			bb.set_corner_radius_all(6)
			bgp.add_theme_stylebox_override("panel", bb)
			add_child(bgp)
			move_child(bgp, badge.get_index())

	if not enabled:
		modulate = Color(0.55, 0.52, 0.52)
	mouse_entered.connect(_hover.bind(true))
	mouse_exited.connect(_hover.bind(false))


func _label(text: String, fsize: int, color: Color, pos: Vector2, sz: Vector2) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.size = sz
	l.add_theme_font_size_override("font_size", fsize)
	l.add_theme_color_override("font_color", color)
	l.add_theme_constant_override("outline_size", 4)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l


func _gem(pos: Vector2, radius: float, color: Color, text: String, fsize: int) -> void:
	var p := Panel.new()
	p.position = pos
	p.size = Vector2(radius, radius) * 2.0
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(int(radius))
	sb.set_border_width_all(3)
	sb.border_color = Color("#e8d6a8")
	sb.shadow_color = Color(0, 0, 0, 0.5)
	sb.shadow_size = 4
	p.add_theme_stylebox_override("panel", sb)
	add_child(p)
	var l := _label(text, fsize, Color.WHITE, pos, p.size)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


func place(pos: Vector2, rot: float) -> void:
	base_position = pos
	base_rotation = rot
	position = pos
	rotation = rot


func _hover(on: bool) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	z_index = 20 if on else 0
	_tween.tween_property(self, "position", base_position + (Vector2(0, -95) if on else Vector2.ZERO), 0.14)
	_tween.tween_property(self, "rotation", 0.0 if on else base_rotation, 0.14)
	_tween.tween_property(self, "scale", Vector2(1.18, 1.18) if on else Vector2.ONE, 0.14)


## Click (press and release without dragging) buys into the bench.
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if not event.pressed:
			pressed.emit()


## Press and drag the card onto the battlefield to buy and play it there.
func _get_drag_data(_at: Vector2) -> Variant:
	if not enabled or drag_payload.is_empty():
		return null
	set_drag_preview(DragPreview.make(_art_tex))
	modulate.a = 0.35
	return drag_payload


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END:
		modulate.a = 1.0
