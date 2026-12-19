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
	check(s.round_no == 1 and s.gold == 3 and s.egold == 3 and s.cap == 3 and s.hand.size() == 5, "round 1: 3 gold, cap 3, 5-card hand")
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
	s.gold = 5
	var r := s.buy(0)
	check(r.ok and s.copies(s.board, s.bench, "okcu", 2) == 1, "buying the 3rd copy merges even with a full bench")

	# spells wait for their class
	s.board = [s.make_unit("kalkan"), null, null, null, null, null]
	s.spells = []
	s.hand = ["atesTopu"]
	s.gold = 5
	r = s.buy(0)
	check(r.ok and "bekliyor" in r.msg, "spell without a caster on board waits in the book")
	s.spells = [{"id": "ayIsigi", "star": 1}, {"id": "ayIsigi", "star": 1}, {"id": "ayIsigi", "star": 1}]
	check(s.merge_spells(s.spells) == 2 and s.spells.size() == 1, "three spell copies merge")

	# board cap
	s.board = [s.make_unit("kalkan"), s.make_unit("kalkan"), s.make_unit("kalkan"), null, null, null]
	s.bench = [s.make_unit("kilic"), null, null, null, null, null]
	s.cap = 3
	check(s.move_unit("bench", 0, "board", 3) != "", "board cap blocks a 4th unit in round 1")

	# gold carries over and round income is added
	var g := FightState.new(cfg, 2)
	g.new_game()
	g.gold = 5
	g.egold = 2
	g.start_round()
	check(g.gold == 5 + cfg.income_for(2) and g.egold == 2 + cfg.income_for(2), "gold carries over and round income is added")
	g.round_no = 40
	check(g.round_income() == cfg.round_income[cfg.round_income.size() - 1], "last round income value repeats")

	# kill gold by star, both sides
	for star in [1, 2, 3]:
		var ks := FightState.new(cfg, 3)
		ks.new_game()
		ks.board = [null, ks.make_unit("kalkan"), null, null, null, null]
		ks.eboard = [null, ks.make_unit("iskelet"), null, null, null, null]
		ks.eboard[1].star = star
		var sim := BattleSim.new(ks)
		var dead_e: BattleSim.Fighter = sim.alive(1)[0]
		sim._revived = true
		sim._die(dead_e)
		var ev: Dictionary = sim.events.back()
		check(ev.type == "gold" and ev.side == 0 and ev.amount == cfg.kill_gold[star - 1] and ev.target == dead_e, "killing a star-%d enemy pays the player %d gold" % [star, cfg.kill_gold[star - 1]])
		var dead_p: BattleSim.Fighter = sim.alive(0)[0]
		sim._die(dead_p)
		check(sim.events.back().side == 1 and sim._gold == [cfg.kill_gold[star - 1], cfg.kill_gold[0]], "killing the player's unit pays the enemy by its star")
		sim.step(0.01)
		check(sim.finished and sim.result.gold == [cfg.kill_gold[star - 1], cfg.kill_gold[0]], "battle result sums gold per side")
		var before := ks.gold
		ks.apply_battle_result(sim.result)
		check(ks.gold == before + cfg.kill_gold[star - 1] and ks.egold == 3 + cfg.kill_gold[0], "apply_battle_result adds earned gold")

	# enemy spends its own gold, not the player's
	var es := FightState.new(cfg, 4)
	es.new_game()
	es.gold = 99
	es.egold = 6
	es.eboard = [null, es.make_unit("iskelet"), null, null, null, null]
	es.cap = 6
	es.begin_enemy_phase()
	var acts := es.enemy_turn()
	check(es.gold == 99 and es.egold < 6 and es.egold >= 0 and not acts.is_empty(), "enemy spends its own gold only")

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
