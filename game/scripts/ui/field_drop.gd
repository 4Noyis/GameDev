class_name FieldDrop
extends Control
## Invisible full-screen drop target under the rest of the HUD, standing for
## the 3D battlefield. It only catches the mouse while something is being
## dragged, so clicks still reach the board.

signal hovered(data: Dictionary, pos: Vector2)
signal dropped(data: Dictionary, pos: Vector2)
signal drag_ended

## (data: Dictionary, pos: Vector2) -> bool
var accepts: Callable


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _can_drop_data(at: Vector2, data: Variant) -> bool:
	if not data is Dictionary:
		return false
	hovered.emit(data, at)
	return accepts.is_valid() and accepts.call(data, at)


func _drop_data(at: Vector2, data: Variant) -> void:
	dropped.emit(data, at)


## Starts a drag from outside the GUI (a unit picked up on the 3D board).
func begin_drag(data: Dictionary, tex: Texture2D) -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	force_drag(data, DragPreview.make(tex))


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_BEGIN:
		mouse_filter = Control.MOUSE_FILTER_STOP
	elif what == NOTIFICATION_DRAG_END:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		drag_ended.emit()
