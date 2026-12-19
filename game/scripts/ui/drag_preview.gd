class_name DragPreview
extends Control
## The picture that follows the mouse while a card or unit is dragged,
## centred on the cursor.

const SIZE := Vector2(96, 96)


static func make(tex: Texture2D) -> Control:
	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var frame := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.035, 0.04, 0.9)
	sb.set_corner_radius_all(10)
	sb.set_border_width_all(3)
	sb.border_color = Color("#d9b25f")
	frame.add_theme_stylebox_override("panel", sb)
	frame.position = -SIZE / 2.0
	frame.size = SIZE
	root.add_child(frame)
	var art := TextureRect.new()
	art.texture = tex
	art.position = -SIZE / 2.0 + Vector2(5, 5)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.size = SIZE - Vector2(10, 10)
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.clip_contents = true
	var big := tex != null and tex.get_width() >= 128
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if big else CanvasItem.TEXTURE_FILTER_NEAREST
	root.add_child(art)
	root.modulate = Color(1, 1, 1, 0.9)
	return root
