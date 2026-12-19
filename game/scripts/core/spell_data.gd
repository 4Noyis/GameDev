class_name SpellData
extends Resource
## A spell card. Cast only while a unit of `unit_class` is on the board.

@export var id: String = ""
@export var display_name: String = ""
@export_enum("tank", "sav", "okcu", "buyu", "sifa") var unit_class: String = "buyu"
@export var cost: int = 2
## Text with {v} replaced by the value for the current star level.
@export var description: String = ""
## Value per star level (1, 2, 3).
@export var values: PackedFloat32Array = PackedFloat32Array([100.0, 180.0, 300.0])
## fire / ice / moon / soul (placeholder icon).
@export var icon_kind: String = "fire"
## Painted card art; falls back to the placeholder icon when empty.
@export_file("*.png") var icon_path: String = ""
