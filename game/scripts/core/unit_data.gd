class_name UnitData
extends Resource
## A character card: the unit it puts on the board.

@export var id: String = ""
@export var display_name: String = ""
@export_enum("insan", "elf", "cuce", "olu") var race: String = "insan"
@export_enum("tank", "sav", "okcu", "buyu", "sifa") var unit_class: String = "tank"
@export var cost: int = 1
@export var hp: float = 500.0
@export var atk: float = 40.0
@export var attack_speed: float = 0.7
## 1 = melee; otherwise range in tiles (1 tile = 70 sim units).
@export var attack_range: float = 1.0
@export var armor: float = 0.0
## "" for melee, else arrow / bolt / moon / soul.
@export var projectile: String = ""
@export var big: bool = false
@export var short: bool = false
## Placeholder pixel-art palette (see PixelArt). Replace with real sprites later.
@export var palette: Dictionary = {}
