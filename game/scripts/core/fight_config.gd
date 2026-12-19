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
@export var start_mana: int = 3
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
