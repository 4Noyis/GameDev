class_name RosterView
extends VBoxContainer
## The bench as a column of portrait slots along the left edge. A unit is
## dragged from here onto a board slot; board units and hand cards can be
## dropped here. A plain click selects, as before.

signal slot_pressed(index: int)
signal dropped(data: Dictionary, index: int)

const SLOT := Vector2(190, 78)
const INK := Color("#efe4d6")
const MUTE := Color("#a89a8e")
const GOLD := Color("#d9b25f")

var _slots: Array = []


func build(count: int) -> void:
	add_theme_constant_override("separation", 8)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var head := Label.new()
	head.text = "Yedek"
	head.add_theme_font_override("font", FightUI.title_font())
	head.add_theme_font_size_override("font_size", 20)
	head.add_theme_color_override("font_color", MUTE)
	head.add_theme_constant_override("outline_size", 6)
	head.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	add_child(head)
	for i in count:
		var s := RosterSlot.new()
		s.index = i
		s.custom_minimum_size = SLOT
		s.pressed.connect(func(): slot_pressed.emit(i))
		s.dropped.connect(func(d): dropped.emit(d, i))
		add_child(s)
		_slots.append(s)


## bench: Array of unit dictionaries or null. art(id) -> Texture2D.
func show_units(cfg: FightConfig, bench: Array, art: Callable, selected: int, can_drag: bool) -> void:
	for i in _slots.size():
		var u = bench[i] if i < bench.size() else null
		_slots[i].show_unit(cfg, u, art.call(u.id) if u != null else null, i == selected, can_drag)


class RosterSlot extends Panel:
	signal pressed
	signal dropped(data: Dictionary)

	var index := 0
	var can_drag := false
	var unit = null
	var _art: TextureRect
	var _name: Label
	var _stars: Label
	var _style: StyleBoxFlat
	var _drop_hover := false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		_style = StyleBoxFlat.new()
		_style.set_corner_radius_all(8)
		_style.set_border_width_all(2)
		_style.shadow_color = Color(0, 0, 0, 0.5)
		_style.shadow_size = 6
		add_theme_stylebox_override("panel", _style)
		var art_bg := ColorRect.new()
		art_bg.color = Color("#0d0a0c")
		art_bg.position = Vector2(6, 6)
		art_bg.size = Vector2(66, 66)
		art_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(art_bg)
		_art = TextureRect.new()
		_art.position = Vector2(7, 7)
		_art.size = Vector2(64, 64)
		_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		_art.clip_contents = true
		_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_art)
		_name = _make_label(Vector2(80, 10), 15, INK)
		_name.add_theme_font_override("font", FightUI.title_font())
		_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_name.size = Vector2(104, 40)
		_stars = _make_label(Vector2(80, 50), 15, GOLD)

	func _make_label(pos: Vector2, fsize: int, color: Color) -> Label:
		var l := Label.new()
		l.position = pos
		l.add_theme_font_size_override("font_size", fsize)
		l.add_theme_color_override("font_color", color)
		l.add_theme_constant_override("outline_size", 4)
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(l)
		return l

	func show_unit(cfg: FightConfig, u, tex: Texture2D, selected: bool, drag_ok: bool) -> void:
		unit = u
		can_drag = drag_ok and u != null
		_art.texture = tex
		var big := tex != null and tex.get_width() >= 128
		_art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if big else CanvasItem.TEXTURE_FILTER_NEAREST
		_name.text = cfg.unit(u.id).display_name if u != null else ""
		_stars.text = "★".repeat(u.star) if u != null else ""
		mouse_default_cursor_shape = Control.CURSOR_DRAG if can_drag else Control.CURSOR_ARROW
		_restyle(selected)

	func _restyle(selected: bool) -> void:
		var filled := unit != null
		_style.bg_color = Color(0.09, 0.06, 0.06, 0.92) if filled else Color(0.05, 0.035, 0.04, 0.6)
		if _drop_hover:
			_style.border_color = Color(1.0, 0.42, 0.24)
		elif selected:
			_style.border_color = GOLD
		else:
			_style.border_color = Color("#5a4126") if filled else Color("#2e2224")

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			pressed.emit()

	func _get_drag_data(_at: Vector2) -> Variant:
		if not can_drag:
			return null
		set_drag_preview(DragPreview.make(_art.texture))
		return {"type": "unit", "kind": "bench", "index": index}

	func _can_drop_data(_at: Vector2, data: Variant) -> bool:
		var ok: bool = data is Dictionary and data.get("type", "") in ["unit", "card"]
		if ok != _drop_hover:
			_drop_hover = ok
			_restyle(false)
		return ok

	func _drop_data(_at: Vector2, data: Variant) -> void:
		_drop_hover = false
		_restyle(false)
		dropped.emit(data)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_MOUSE_EXIT or what == NOTIFICATION_DRAG_END:
			if _drop_hover:
				_drop_hover = false
				_restyle(false)
