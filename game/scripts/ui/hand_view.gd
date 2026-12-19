class_name HandView
extends Control
## The hand as a fan of playing cards along the bottom edge of the screen.

signal card_pressed(index: int)

const MAX_SPREAD := 205.0
const ANGLE_STEP := 0.045  # radians per card from the middle
const ARC_DROP := 7.0      # pixels per card squared from the middle


func show_hand(cfg: FightConfig, state: FightState, art: Callable, can_play: bool) -> void:
	for c in get_children():
		c.queue_free()
	var n := state.hand.size()
	if n == 0:
		return
	var spread := minf(MAX_SPREAD, 1040.0 / n)
	var center := size.x / 2.0
	for i in n:
		var card := CardView.new()
		add_child(card)
		var id: String = state.hand[i]
		card.setup(cfg, state, id, art.call(id), can_play and state.gold >= cfg.cost_of(id))
		var k := i - (n - 1) / 2.0
		var pos := Vector2(center + k * spread - CardView.SIZE.x / 2.0, size.y - CardView.SIZE.y + k * k * ARC_DROP)
		card.place(pos, k * ANGLE_STEP)
		card.drag_payload = {"type": "card", "index": i}
		card.pressed.connect(func(): card_pressed.emit(i))
