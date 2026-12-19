class_name AutoPlayer
extends RefCounted
## Simple bot for the player side: buys what it can afford and fills the board.
## Used by tests and by `--autoplay` runs.


## Gold at which the bot refreshes its hand when nothing in it is buyable.
const REROLL_AT := 4


static func prep(s: FightState) -> void:
	var rerolled := false
	for guard in 12:
		var bought := false
		for i in s.hand.size():
			if s.cfg.cost_of(s.hand[i]) <= s.gold and s.buy(i).ok:
				bought = true
				break
		if not bought:
			# Don't hoard: with spare gold, refresh the hand once and keep buying.
			if not rerolled and s.gold >= REROLL_AT and s.reroll():
				rerolled = true
				continue
			break
	for i in FightState.BENCH_SIZE:
		var u = s.bench[i]
		if u == null or s.on_board() >= s.cap:
			continue
		var c := s.cfg.unit(u.id).unit_class
		var pref := [1, 0, 2, 4, 3, 5] if c in ["tank", "sav"] else [4, 3, 5, 1, 0, 2]
		for j in pref:
			if s.board[j] == null:
				s.move_unit("bench", i, "board", j)
				break


## Plays a whole fight without visuals. Returns the finished state.
static func play_fight(cfg: FightConfig, seed_value: int) -> FightState:
	var s := FightState.new(cfg, seed_value)
	s.new_game()
	for guard in cfg.max_rounds + 1:
		prep(s)
		s.begin_enemy_phase()
		s.enemy_turn()
		var sim := BattleSim.new(s)
		var steps := 0
		while not sim.finished and steps < 4000:
			sim.step(1.0 / 60.0)
			steps += 1
		s.apply_battle_result(sim.result)
		if s.over != "":
			break
		s.start_round()
	return s
