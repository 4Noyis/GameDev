class_name BattleSim
extends RefCounted
## Auto battle of one round, no visuals. Positions are in the prototype's
## 2D field units (x 0-960 across, y 222-390 depth) so balance carries over.
## Visual code reads `fighters`, `projectiles` and drains `events`.

const ROWS := [238.0, 302.0, 366.0]
const MELEE_REACH := 60.0
const RANGE_UNIT := 70.0
const SEPARATION := 44.0
const MOVE_SPEED := 85.0
const SLOW_MOVE_SPEED := 45.0
const COMMANDER_RUSH_TIME := 4.0
const COMMANDER_RUSH_MULT := 1.3


class Fighter:
	extends RefCounted
	var side := 0
	var id := ""
	var data: UnitData
	var star := 1
	var hp := 0.0
	var max_hp := 0.0
	var atk := 0.0
	var attack_speed := 0.7
	var armor := 0.0
	var lifesteal := 0.0
	var pos := Vector2.ZERO
	var face := 1
	var cd := 0.0
	var mana := 0.0
	var spells: Array = []
	var spell_index := 0
	var target = null
	var lunge := 0.0
	var flash := 0.0
	var slow := 0.0
	var dead := false
	var dead_time := 0.0


class Projectile:
	extends RefCounted
	var pos := Vector2.ZERO
	var target: Fighter
	var source: Fighter
	var damage := 0.0
	var kind := ""
	var speed := 480.0
	var on_hit: Callable
	var done := false


var cfg: FightConfig
var fighters: Array = []
var projectiles: Array = []
var events: Array = []
var time := 0.0
var finished := false
var result: Dictionary = {}
var _revived := false
var _gold := [0, 0]
var _sudden := false


static func slot_pos(side: int, i: int) -> Vector2:
	var back := i >= 3
	var x := 0.0
	if side == 0:
		x = 210.0 if back else 340.0
	else:
		x = 750.0 if back else 620.0
	return Vector2(x, ROWS[i % 3])


func _init(state: FightState) -> void:
	cfg = state.cfg
	var boards := [state.board, state.eboard]
	var books := [state.spells, state.espells]
	for side in 2:
		var bd: Array = boards[side]
		var rc := state.race_counts(bd)
		for i in bd.size():
			var u = bd[i]
			if u == null:
				continue
			var d := cfg.unit(u.id)
			var f := Fighter.new()
			var m: float = cfg.star_mult[u.star - 1]
			var k := 2.0 if rc.get(d.race, 0) >= 2 else 1.0
			f.side = side
			f.id = u.id
			f.data = d
			f.star = u.star
			f.max_hp = d.hp * m
			f.atk = d.atk * m
			f.attack_speed = d.attack_speed
			f.armor = d.armor
			match d.race:
				"insan": f.max_hp *= 1.0 + 0.1 * k
				"elf": f.attack_speed *= 1.0 + 0.1 * k
				"cuce": f.armor += 10.0 * k
				"olu": f.lifesteal = 0.1 * k
			f.hp = f.max_hp
			f.pos = slot_pos(side, i)
			f.face = -1 if side else 1
			f.cd = 0.3 + state.rng.randf() * 0.4
			for s in books[side]:
				if cfg.spell(s.id).unit_class == d.unit_class:
					f.spells.append(s)
			fighters.append(f)


func alive(side: int) -> Array:
	return fighters.filter(func(f): return not f.dead and f.side == side)


func _nearest(f: Fighter) -> Fighter:
	var best: Fighter = null
	var bd := INF
	for o in fighters:
		if not o.dead and o.side != f.side:
			var d := Vector2(o.pos.x - f.pos.x, (o.pos.y - f.pos.y) * 1.4).length()
			if d < bd:
				bd = d
				best = o
	return best


func step(dt: float) -> void:
	if finished:
		return
	time += dt
	var sd := 2.0 if time >= cfg.sudden_death_time else 1.0
	if sd > 1.0 and not _sudden:
		_sudden = true
		events.append({"type": "sudden_death"})
	for f in fighters:
		if f.dead:
			f.dead_time += dt
			continue
		f.cd -= dt
		f.lunge = maxf(0.0, f.lunge - dt)
		f.flash = maxf(0.0, f.flash - dt)
		f.slow = maxf(0.0, f.slow - dt)
		if f.target == null or f.target.dead:
			f.target = _nearest(f)
		var t: Fighter = f.target
		if t == null:
			continue
		var delta: Vector2 = t.pos - f.pos
		var dist := maxf(delta.length(), 0.001)
		f.face = 1 if delta.x >= 0.0 else -1
		var reach: float = f.data.attack_range * RANGE_UNIT if f.data.attack_range > 1.0 else MELEE_REACH
		if dist > reach:
			f.pos += delta / dist * (SLOW_MOVE_SPEED if f.slow > 0.0 else MOVE_SPEED) * dt
		elif f.cd <= 0.0:
			var rate: float = f.attack_speed
			if f.side == 0 and time < COMMANDER_RUSH_TIME:
				rate *= COMMANDER_RUSH_MULT
			if f.slow > 0.0:
				rate *= 0.6
			f.cd = 1.0 / rate
			if f.data.projectile != "":
				_shoot(f, t, f.atk * sd, f.data.projectile, Callable())
			else:
				f.lunge = 0.18
				events.append({"type": "melee", "source": f})
				hit(f, t, f.atk * sd, false)
			if not f.spells.is_empty():
				f.mana = minf(100.0, f.mana + 14.0)
		if not f.spells.is_empty() and f.mana >= 100.0:
			_cast(f, sd)
	_separate()
	_move_projectiles(dt)
	var a := alive(0)
	var b := alive(1)
	if a.is_empty() or b.is_empty() or time >= cfg.round_time:
		_finish(a, b)


func _separate() -> void:
	for i in fighters.size():
		for j in range(i + 1, fighters.size()):
			var a: Fighter = fighters[i]
			var b: Fighter = fighters[j]
			if a.dead or b.dead:
				continue
			var d: Vector2 = b.pos - a.pos
			var l := maxf(d.length(), 0.01)
			if l < SEPARATION:
				var p := (SEPARATION - l) / 2.0
				var n := d / l
				a.pos -= Vector2(n.x * p, n.y * p * 0.6)
				b.pos += Vector2(n.x * p, n.y * p * 0.6)
	for f in fighters:
		f.pos = Vector2(clampf(f.pos.x, 30.0, 930.0), clampf(f.pos.y, 222.0, 390.0))


func _shoot(src: Fighter, t: Fighter, dmg: float, kind: String, on_hit: Callable, speed := 480.0) -> void:
	var p := Projectile.new()
	p.pos = src.pos + Vector2(src.face * 22.0, 0.0)
	p.target = t
	p.source = src
	p.damage = dmg
	p.kind = kind
	p.speed = speed
	p.on_hit = on_hit
	projectiles.append(p)


func _move_projectiles(dt: float) -> void:
	for p in projectiles:
		if p.target.dead:
			p.done = true
			continue
		var d: Vector2 = p.target.pos - p.pos
		var l := d.length()
		if l < 14.0:
			p.done = true
			if p.on_hit.is_valid():
				p.on_hit.call()
			else:
				hit(p.source, p.target, p.damage, false)
		else:
			p.pos += d / l * minf(l, p.speed * dt)
	projectiles = projectiles.filter(func(p): return not p.done)


func hit(src: Fighter, t: Fighter, amount: float, magic: bool) -> void:
	if t.dead:
		return
	var d := maxi(1, roundi(amount if magic else amount * 100.0 / (100.0 + t.armor)))
	t.hp -= d
	t.flash = 0.12
	if not t.spells.is_empty():
		t.mana = minf(100.0, t.mana + 6.0)
	if src != null and src.lifesteal > 0.0 and not src.dead:
		src.hp = minf(src.max_hp, src.hp + d * src.lifesteal)
	events.append({"type": "hit", "target": t, "amount": d, "magic": magic})
	if t.hp <= 0.0:
		_die(t)


func heal(t: Fighter, v: float) -> void:
	if t.dead:
		return
	t.hp = minf(t.max_hp, t.hp + v)
	events.append({"type": "heal", "target": t, "amount": roundi(v)})


func _die(t: Fighter) -> void:
	# Enemy commander passive (Ölü Çağrısı): first death each round revives at 40%.
	if t.side == 1 and not _revived:
		_revived = true
		t.hp = t.max_hp * 0.4
		events.append({"type": "revive", "target": t})
		return
	t.dead = true
	t.hp = 0.0
	t.dead_time = 0.0
	events.append({"type": "die", "target": t})
	# The other side earns gold for the kill, by the dead unit's star.
	var g := cfg.kill_gold_for(t.star)
	var side := 1 - t.side
	_gold[side] += g
	events.append({"type": "gold", "side": side, "amount": g, "target": t})


func _cast(f: Fighter, sd: float) -> void:
	f.mana = 0.0
	var s: Dictionary = f.spells[f.spell_index % f.spells.size()]
	f.spell_index += 1
	var sp := cfg.spell(s.id)
	var v: float = sp.values[s.star - 1] * sd
	events.append({"type": "cast", "source": f, "spell": sp})
	var foes := fighters.filter(func(o): return not o.dead and o.side != f.side)
	var t: Fighter = f.target if f.target != null and not f.target.dead else (foes[0] if not foes.is_empty() else null)
	match s.id:
		"atesTopu":
			if t != null:
				var blast := func() -> void:
					events.append({"type": "blast", "target": t})
					hit(f, t, v, true)
					for o in foes:
						if o != t and o.pos.distance_to(t.pos) < 95.0:
							hit(f, o, v / 2.0, true)
				_shoot(f, t, v, "fire", blast, 380.0)
		"buz":
			for o in foes:
				o.slow = 2.0
				hit(f, o, v, true)
		"ayIsigi":
			var allies := fighters.filter(func(o): return not o.dead and o.side == f.side)
			allies.sort_custom(func(a, b): return a.hp / a.max_hp < b.hp / b.max_hp)
			for a in allies.slice(0, 3):
				heal(a, v)
		"ruh":
			if t != null:
				var drain := func() -> void:
					hit(f, t, v, true)
					var allies := fighters.filter(func(o): return not o.dead and o.side == f.side)
					allies.sort_custom(func(a, b): return a.hp / a.max_hp < b.hp / b.max_hp)
					if not allies.is_empty():
						heal(allies[0], v * 0.6)
				_shoot(f, t, v, "soul", drain, 360.0)


func _finish(a: Array, b: Array) -> void:
	finished = true
	var w := -1
	if not a.is_empty() and b.is_empty():
		w = 0
	elif not b.is_empty() and a.is_empty():
		w = 1
	elif not a.is_empty() and not b.is_empty():
		if a.size() != b.size():
			w = 0 if a.size() > b.size() else 1
		else:
			var ha := 0.0
			var hb := 0.0
			for f in a:
				ha += f.hp / f.max_hp
			for f in b:
				hb += f.hp / f.max_hp
			w = -1 if absf(ha - hb) < 0.05 else (0 if ha > hb else 1)
	var dmg := 0
	if w >= 0:
		dmg = cfg.base_round_damage
		for f in (a if w == 0 else b):
			dmg += f.data.cost * f.star
	result = {"winner": w, "dmg": dmg, "timeout": time >= cfg.round_time, "gold": _gold.duplicate()}
