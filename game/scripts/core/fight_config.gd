class_name FightConfig
extends Resource
## Everything one fight needs: cards, decks, commanders and balance numbers.

@export var units: Array = []
@export var spells: Array = []
@export var player_commander: CommanderData
@export var enemy_commander: CommanderData
## card id -> copies
@export var player_deck: Dictionary = {}
@export var enemy_deck: Dictionary = {}
@export var player_start_unit: String = "kalkan"
@export var enemy_start_unit: String = "iskelet"
@export var max_rounds: int = 5
@export var start_hp: int = 20
## Gold before round 1 income.
@export var start_gold: int = 0
## Gold added at each prep phase, indexed by round; the last value repeats.
@export var round_income: PackedInt32Array = PackedInt32Array([3, 3, 4, 4, 5])
## Gold the other side earns when a unit dies, indexed by the dead unit's star - 1.
@export var kill_gold: PackedInt32Array = PackedInt32Array([1, 2, 4])
@export var reroll_cost: int = 1
@export var star_mult: PackedFloat32Array = PackedFloat32Array([1.0, 1.8, 3.2])
@export var round_time: float = 30.0
@export var sudden_death_time: float = 20.0
@export var base_round_damage: int = 2
@export var race_bonus: Dictionary = {
	"insan": "+%{n}0 can", "elf": "+%{n}0 saldırı hızı", "cuce": "+{n}0 zırh", "olu": "%{n}0 can çalma"}

var _units: Dictionary = {}
var _spells: Dictionary = {}


func _index() -> void:
	if _units.is_empty():
		for u in units:
			_units[u.id] = u
		for s in spells:
			_spells[s.id] = s


func unit(id: String) -> UnitData:
	_index()
	return _units.get(id)


func spell(id: String) -> SpellData:
	_index()
	return _spells.get(id)


func is_spell(id: String) -> bool:
	return spell(id) != null


func income_for(round_no: int) -> int:
	if round_income.is_empty():
		return 0
	return round_income[clampi(round_no - 1, 0, round_income.size() - 1)]


func kill_gold_for(star: int) -> int:
	if kill_gold.is_empty():
		return 0
	return kill_gold[clampi(star - 1, 0, kill_gold.size() - 1)]


func cost_of(id: String) -> int:
	return spell(id).cost if is_spell(id) else unit(id).cost


func card_name(id: String) -> String:
	return spell(id).display_name if is_spell(id) else unit(id).display_name


static func race_name(race: String) -> String:
	return {"insan": "İnsan", "elf": "Elf", "cuce": "Cüce", "olu": "Ölümsüz"}.get(race, race)


static func class_name_tr(c: String) -> String:
	return {"tank": "Savunucu", "sav": "Savaşçı", "okcu": "Okçu", "buyu": "Büyücü", "sifa": "Şifacı"}.get(c, c)


func race_bonus_text(race: String, count: int) -> String:
	var k := 2 if count >= 2 else 1
	return String(race_bonus.get(race, "")).replace("{n}", str(k))
