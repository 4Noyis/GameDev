class_name FightState
extends RefCounted
## Rules of one fight, with no visuals: rounds, gold, hand-as-market, bench,
## board, spellbook, 3-copy merges, the enemy NPC's card play and round damage.
## Units and spells are plain dictionaries {uid, id, star} / {id, star}.

signal changed

const BOARD_SIZE := 6   # 0-2 front column, 3-5 back column
const BENCH_SIZE := 6
const HAND_SIZE := 5

var cfg: FightConfig
var rng := RandomNumberGenerator.new()
var round_no := 0
var hp := 0
var ehp := 0
## Player gold and the enemy NPC's gold. Both carry over between rounds.
var gold := 0
var egold := 0
var cap := 3
var deck: Array = []
var edeck: Array = []
var hand: Array = []
var bench: Array = []
var board: Array = []
var eboard: Array = []
var spells: Array = []
var espells: Array = []
## "" while running, else "win" / "lose" / "draw".
var over := ""
var last_result: Dictionary = {}
var _uid := 1


func _init(config: FightConfig, seed_value: int = -1) -> void:
	cfg = config
	if seed_value >= 0:
		rng.seed = seed_value
	else:
		rng.randomize()


func new_game() -> void:
	round_no = 0
	gold = cfg.start_gold
	egold = cfg.start_gold
	hp = cfg.start_hp
	ehp = cfg.start_hp
	deck = _make_deck(cfg.player_deck)
	edeck = _make_deck(cfg.enemy_deck)
	hand = []
	spells = []
	espells = []
	bench = _empty(BENCH_SIZE)
	board = _empty(BOARD_SIZE)
	eboard = _empty(BOARD_SIZE)
	over = ""
	last_result = {}
	deck.erase(cfg.player_start_unit)
	board[1] = make_unit(cfg.player_start_unit)
	edeck.erase(cfg.enemy_start_unit)
	eboard[1] = make_unit(cfg.enemy_start_unit)
	start_round()


func start_round() -> void:
	round_no += 1
	var inc := round_income()
	gold += inc
	egold += inc
	cap = mini(round_no + 2, BOARD_SIZE)
	deck.append_array(hand)
	hand = draw_cards(deck, HAND_SIZE)
	changed.emit()


## Gold added to both sides at the start of this round's prep phase.
func round_income() -> int:
	return cfg.income_for(round_no)


# ---------- helpers ----------

func make_unit(id: String) -> Dictionary:
	_uid += 1
	return {"uid": _uid, "id": id, "star": 1}


func draw_cards(from: Array, n: int) -> Array:
	var r: Array = []
	for i in n:
		if from.is_empty():
			break
		r.append(from.pop_at(rng.randi_range(0, from.size() - 1)))
	return r


func copies(bd: Array, bn: Array, id: String, star: int) -> int:
	var n := 0
	for u in bd + bn:
		if u != null and u.id == id and u.star == star:
			n += 1
	return n


func on_board() -> int:
	return BOARD_SIZE - board.count(null)


func has_class(c: String, bd: Array = []) -> bool:
	for u in (bd if not bd.is_empty() else board):
		if u != null and cfg.unit(u.id).unit_class == c:
			return true
	return false


func race_counts(bd: Array) -> Dictionary:
	var rc := {}
	for u in bd:
		if u != null:
			var r: String = cfg.unit(u.id).race
			rc[r] = rc.get(r, 0) + 1
	return rc


## Merges 3 copies of `id` of the same star into one star+1, twice if possible.
## Board copies are kept over bench copies. `pending` is a unit not yet placed.
func merge(bd: Array, bn: Array, id: String, pending = null) -> int:
	var res := 0
	for star in [1, 2]:
		var loc: Array = []
		for i in bd.size():
			if bd[i] != null and bd[i].id == id and bd[i].star == star:
				loc.append(["b", i])
		for i in bn.size():
			if bn[i] != null and bn[i].id == id and bn[i].star == star:
				loc.append(["n", i])
		if pending != null and pending.star == star:
			loc.append(["p", -1])
		if loc.size() >= 3:
			var keep: Array = loc[0]
			var target: Array = bd if keep[0] == "b" else bn
			target[keep[1]].star = star + 1
			for k in [1, 2]:
				var l: Array = loc[k]
				match l[0]:
					"b": bd[l[1]] = null
					"n": bn[l[1]] = null
					_: pending = null
			res = star + 1
	return res


func merge_spells(arr: Array) -> int:
	var up := 0
	for star in [1, 2]:
		var ids := {}
		for s in arr:
			if s.star == star:
				ids[s.id] = true
		for id in ids:
			var m := arr.filter(func(s): return s.id == id and s.star == star)
			while m.size() >= 3:
				for s in m.slice(0, 3):
					arr.erase(s)
				arr.append({"id": id, "star": star + 1})
				up = star + 1
				m = arr.filter(func(s): return s.id == id and s.star == star)
	return up


# ---------- player actions ----------

## Returns {ok: bool, msg: String}.
func buy(i: int) -> Dictionary:
	if i < 0 or i >= hand.size():
		return {"ok": false, "msg": ""}
	var id: String = hand[i]
	var c := cfg.cost_of(id)
	if gold < c:
		return {"ok": false, "msg": "Yeterli gold yok"}
	if cfg.is_spell(id):
		gold -= c
		hand.remove_at(i)
		spells.append({"id": id, "star": 1})
		var sp := cfg.spell(id)
		var up_s := merge_spells(spells)
		var msg := ""
		if up_s:
			msg = "%s ★%d oldu!" % [sp.display_name, up_s]
		elif has_class(sp.unit_class):
			msg = "%s büyü kitabına eklendi" % sp.display_name
		else:
			msg = "%s bekliyor: sahada %s gerek" % [sp.display_name, FightConfig.class_name_tr(sp.unit_class)]
		changed.emit()
		return {"ok": true, "msg": msg}
	var same := copies(board, bench, id, 1)
	var free := bench.find(null)
	if free < 0 and same < 2:
		return {"ok": false, "msg": "Yedek sıra dolu: birlik sat ya da sahaya koy"}
	gold -= c
	hand.remove_at(i)
	var u := make_unit(id)
	if free >= 0:
		bench[free] = u
	var up := merge(board, bench, id, null if free >= 0 else u)
	changed.emit()
	return {"ok": true, "msg": ("%s ★%d oldu!" % [cfg.unit(id).display_name, up]) if up else "", "merged": up}


func reroll() -> bool:
	if gold < cfg.reroll_cost:
		return false
	gold -= cfg.reroll_cost
	deck.append_array(hand)
	hand = draw_cards(deck, HAND_SIZE)
	changed.emit()
	return true


func _arr(kind: String) -> Array:
	return bench if kind == "bench" else board


## Moves/swaps a unit between bench and board. Returns an error text or "".
func move_unit(from_kind: String, i: int, to_kind: String, j: int) -> String:
	var src := _arr(from_kind)
	var dst := _arr(to_kind)
	if from_kind == "bench" and to_kind == "board" and dst[j] == null and on_board() >= cap:
		return "Sahada en fazla %d birlik olabilir" % cap
	var t = dst[j]
	dst[j] = src[i]
	src[i] = t
	changed.emit()
	return ""


## Sells a unit back into the deck for its full gold value.
func sell(kind: String, i: int) -> int:
	var arr := _arr(kind)
	var u = arr[i]
	if u == null:
		return 0
	var n := int(pow(3, u.star - 1))
	var refund := cfg.unit(u.id).cost * n
	gold += refund
	for k in n:
		deck.append(u.id)
	arr[i] = null
	changed.emit()
	return refund


func begin_enemy_phase() -> void:
	deck.append_array(hand)
	hand = []


# ---------- enemy NPC ----------

func _enemy_score(id: String) -> float:
	if cfg.is_spell(id):
		return 5.0 + rng.randf() * 2.0 if has_class(cfg.spell(id).unit_class, eboard) else 0.0
	var d := cfg.unit(id)
	var same := copies(eboard, [], id, 1)
	if same >= 2:
		return 12.0
	if BOARD_SIZE - eboard.count(null) >= cap:
		return 0.0
	var front := 0
	for i in 3:
		if eboard[i] != null:
			front += 1
	return d.cost * 2.0 + rng.randf() * 2.0 + (3.0 if same else 0.0) + (3.0 if d.unit_class == "tank" and front < 2 else 0.0)


func _place_enemy(u: Dictionary) -> int:
	if copies(eboard, [], u.id, 1) >= 2:
		return -1
	var c := cfg.unit(u.id).unit_class
	var pref := [1, 0, 2, 4, 3, 5] if c in ["tank", "sav"] else [4, 3, 5, 1, 0, 2]
	for i in pref:
		if eboard[i] == null and BOARD_SIZE - eboard.count(null) < cap:
			eboard[i] = u
			return i
	return -1


## The NPC plays its cards with its own gold (same income and kill gold as the player).
## Returns actions [{text, after (board copy), slot}] for the reveal animation.
func enemy_turn() -> Array:
	var acts: Array = []
	var ehand := draw_cards(edeck, HAND_SIZE)
	var rerolled := false
	for g in 25:
		var best := -1
		var best_score := 0.0
		for i in ehand.size():
			var sc := _enemy_score(ehand[i])
			if sc > best_score and cfg.cost_of(ehand[i]) <= egold:
				best_score = sc
				best = i
		if best < 0:
			if not rerolled and egold > cfg.reroll_cost:
				egold -= cfg.reroll_cost
				edeck.append_array(ehand)
				ehand = draw_cards(edeck, HAND_SIZE)
				rerolled = true
				acts.append({"text": "Rakip elini yeniledi", "after": eboard.duplicate(true), "slot": -1})
				continue
			break
		var id: String = ehand[best]
		egold -= cfg.cost_of(id)
		ehand.remove_at(best)
		var text := ""
		var slot := -1
		if cfg.is_spell(id):
			espells.append({"id": id, "star": 1})
			var up_s := merge_spells(espells)
			text = "Büyü: %s%s" % [cfg.spell(id).display_name, (" ★%d" % up_s) if up_s else ""]
		else:
			var u := make_unit(id)
			slot = _place_enemy(u)
			var up := merge(eboard, [], id, u if slot < 0 else null)
			if up:
				for i in BOARD_SIZE:
					if eboard[i] != null and eboard[i].id == id and eboard[i].star == up:
						slot = i
			text = "%s%s" % [cfg.unit(id).display_name, (" ★%d" % up) if up else ""]
		acts.append({"text": "Rakip oynadı: " + text, "after": eboard.duplicate(true), "slot": slot})
	edeck.append_array(ehand)
	return acts


# ---------- round result ----------

## result = {winner: 0 player / 1 enemy / -1 draw, dmg: int, timeout: bool}
func apply_battle_result(result: Dictionary) -> void:
	last_result = result
	var earned: Array = result.get("gold", [0, 0])
	gold += earned[0]
	egold += earned[1]
	if result.winner == 0:
		ehp = maxi(0, ehp - result.dmg)
	elif result.winner == 1:
		hp = maxi(0, hp - result.dmg)
	if hp <= 0:
		over = "lose"
	elif ehp <= 0:
		over = "win"
	elif round_no >= cfg.max_rounds:
		over = "win" if hp > ehp else ("lose" if hp < ehp else "draw")
	changed.emit()


func _make_deck(d: Dictionary) -> Array:
	var r: Array = []
	for k in d:
		for i in int(d[k]):
			r.append(String(k))
	return r


func _empty(n: int) -> Array:
	var a: Array = []
	a.resize(n)
	return a
