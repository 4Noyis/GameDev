extends SceneTree
## Headless checks for the fight rules.
## Run: Godot --headless --path game -s res://tests/test_core.gd

var failures := 0


func check(cond: bool, msg: String) -> void:
	if cond:
		print("ok    ", msg)
	else:
		failures += 1
		printerr("FAIL  ", msg)


func _initialize() -> void:
	var cfg: FightConfig = load("res://data/fight_demo.tres")
	check(cfg != null and cfg.unit("kalkan") != null and cfg.spell("atesTopu") != null, "fight config and cards load")
	var size := 0
	for k in cfg.player_deck:
		size += int(cfg.player_deck[k])
	check(size == 40, "player deck has 40 cards (%d)" % size)

	var s := FightState.new(cfg, 1)
	s.new_game()
	check(s.round_no == 1 and s.mana == 3 and s.cap == 3 and s.hand.size() == 5, "round 1: 3 mana, cap 3, 5-card hand")
	check(s.board[1] != null and s.board[1].id == "kalkan", "player starts with Kalkan Eri on board")

	# 3-copy merge, board copy is kept
	s.board = [null, s.make_unit("kilic"), null, null, null, null]
	s.bench = [s.make_unit("kilic"), null, null, null, null, null]
	s.bench[1] = s.make_unit("kilic")
	var up := s.merge(s.board, s.bench, "kilic")
	check(up == 2 and s.board[1].star == 2 and s.bench[0] == null and s.bench[1] == null, "three copies merge into a 2-star on the board")

	# merge with full bench via pending unit
	s.board = [null, null, null, null, null, null]
	s.bench = []
	for i in 6:
		s.bench.append(s.make_unit("okcu" if i < 2 else "kalkan"))
	s.hand = ["okcu"]
	s.mana = 5
	var r := s.buy(0)
	check(r.ok and s.copies(s.board, s.bench, "okcu", 2) == 1, "buying the 3rd copy merges even with a full bench")

	# spells wait for their class
	s.board = [s.make_unit("kalkan"), null, null, null, null, null]
	s.spells = []
	s.hand = ["atesTopu"]
	s.mana = 5
	r = s.buy(0)
	check(r.ok and "bekliyor" in r.msg, "spell without a caster on board waits in the book")
	s.spells = [{"id": "ayIsigi", "star": 1}, {"id": "ayIsigi", "star": 1}, {"id": "ayIsigi", "star": 1}]
	check(s.merge_spells(s.spells) == 2 and s.spells.size() == 1, "three spell copies merge")

	# board cap
	s.board = [s.make_unit("kalkan"), s.make_unit("kalkan"), s.make_unit("kalkan"), null, null, null]
	s.bench = [s.make_unit("kilic"), null, null, null, null, null]
	s.cap = 3
	check(s.move_unit("bench", 0, "board", 3) != "", "board cap blocks a 4th unit in round 1")

	# whole fights
	var rounds := {}
	var wins := 0
	var n := 40
	var ok := true
	for seed_value in n:
		var f := AutoPlayer.play_fight(cfg, seed_value)
		if f.over == "" or f.round_no > cfg.max_rounds:
			ok = false
		rounds[f.round_no] = rounds.get(f.round_no, 0) + 1
		if f.over == "win":
			wins += 1
	check(ok, "every fight ends within %d rounds" % cfg.max_rounds)
	print("      rounds per fight: ", rounds, "  bot wins: %d/%d" % [wins, n])
	quit(1 if failures > 0 else 0)
