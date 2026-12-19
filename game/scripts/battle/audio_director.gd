class_name AudioDirector
extends Node
## Music, ambience and sound effects for the fight. Effects are named cues,
## each a list of files picked at random, with a small pitch spread.

const CUES := {
	"card": ["res://audio/sfx/rpg_sfx_80/book_01.ogg", "res://audio/sfx/rpg_sfx_80/book_02.ogg", "res://audio/sfx/rpg_sfx_80/book_03.ogg"],
	"merge": ["res://audio/sfx/spells/enchant.wav", "res://audio/sfx/spells/enchant2.wav"],
	"reroll": ["res://audio/sfx/rpg_sfx_80/item_coins_01.ogg", "res://audio/sfx/rpg_sfx_80/item_coins_02.ogg"],
	"coin": ["res://audio/sfx/rpg_sfx_80/item_coins_01.ogg", "res://audio/sfx/rpg_sfx_80/item_coins_02.ogg", "res://audio/sfx/rpg_sfx_80/item_coins_03.ogg"],
	"sell": ["res://audio/sfx/rpg_sfx_80/item_coins_03.ogg", "res://audio/sfx/rpg_sfx_80/item_coins_04.ogg"],
	"place": ["res://audio/sfx/rpg_sfx_80/item_wood_01.ogg", "res://audio/sfx/rpg_sfx_80/item_wood_02.ogg", "res://audio/sfx/rpg_sfx_80/item_wood_03.ogg"],
	"click": ["res://audio/sfx/interface/click_001.ogg", "res://audio/sfx/interface/click_002.ogg"],
	"error": ["res://audio/sfx/interface/error_001.ogg", "res://audio/sfx/interface/error_002.ogg"],
	"enemy_card": ["res://audio/sfx/rpg_sfx_80/book_04.ogg"],
	"battle_start": ["res://audio/sfx/rpg_sound_pack/battle/sword-unsheathe.wav", "res://audio/sfx/rpg_sound_pack/battle/sword-unsheathe2.wav"],
	"hit": ["res://audio/sfx/rpg_sfx_80/blade_01.ogg", "res://audio/sfx/rpg_sfx_80/blade_02.ogg", "res://audio/sfx/rpg_sfx_80/blade_03.ogg",
		"res://audio/sfx/rpg_sound_pack/battle/swing.wav", "res://audio/sfx/rpg_sound_pack/battle/swing2.wav", "res://audio/sfx/rpg_sound_pack/battle/swing3.wav"],
	"heal": ["res://audio/sfx/spells/heal.wav"],
	"cast_atesTopu": ["res://audio/sfx/rpg_sfx_80/spell_fire_01.ogg", "res://audio/sfx/rpg_sfx_80/spell_fire_02.ogg"],
	"cast_buz": ["res://audio/sfx/spells/freeze.wav", "res://audio/sfx/spells/freeze2.wav"],
	"cast_ayIsigi": ["res://audio/sfx/spells/blessing.wav", "res://audio/sfx/spells/blessing2.wav"],
	"cast_ruh": ["res://audio/sfx/spells/curse.wav", "res://audio/sfx/spells/curse2.wav"],
	"blast": ["res://audio/sfx/spells/explode1.wav", "res://audio/sfx/spells/explode2.wav"],
	"die_player": ["res://audio/sfx/rpg_sfx_80/creature_die_01.ogg"],
	"die_enemy": ["res://audio/sfx/ghost_moans/qubodup-GhostMoan01.mp3", "res://audio/sfx/ghost_moans/qubodup-GhostMoan02.mp3", "res://audio/sfx/ghost_moans/qubodup-GhostMoan03.mp3"],
	"revive": ["res://audio/sfx/ghost_moans/qubodup-GhostMoan04.mp3", "res://audio/sfx/spells/warp.wav"],
	"sudden_death": ["res://audio/sfx/spells/curse4.wav"],
	"round_win": ["res://audio/sfx/spells/cheer.wav"],
	"round_lose": ["res://audio/sfx/spells/magicfail.wav"],
}
const VOLUME := {"coin": -10.0, "hit": -14.0, "click": -10.0, "place": -6.0, "die_enemy": -8.0, "revive": -6.0}
const MUSIC := "res://audio/music/dark_forest_theme.mp3"
const AMBIENCE := "res://audio/ambience/dungeon002.ogg"

var _pool: Array[AudioStreamPlayer] = []
var _cache: Dictionary = {}
var _last: Dictionary = {}
var _music: AudioStreamPlayer
var _ambience: AudioStreamPlayer


func _ready() -> void:
	for i in 12:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)
	_ambience = _loop(AMBIENCE, -16.0)
	_music = _loop(MUSIC, -14.0)


func _loop(path: String, db: float) -> AudioStreamPlayer:
	var s: AudioStream = load(path)
	if "loop" in s:
		s.loop = true
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.volume_db = db
	p.autoplay = true
	add_child(p)
	return p


## Plays a cue. Repeats of the same cue closer than min_gap seconds are dropped.
func play(cue: String, min_gap := 0.0) -> void:
	if not CUES.has(cue):
		return
	var now := Time.get_ticks_msec() / 1000.0
	if min_gap > 0.0 and now - float(_last.get(cue, -10.0)) < min_gap:
		return
	_last[cue] = now
	var files: Array = CUES[cue]
	var path: String = files[randi() % files.size()]
	if not _cache.has(path):
		_cache[path] = load(path)
	for p in _pool:
		if not p.playing:
			p.stream = _cache[path]
			p.volume_db = VOLUME.get(cue, -4.0)
			p.pitch_scale = randf_range(0.94, 1.06)
			p.play()
			return


## Music ducks during battle so effects carry the moment.
func set_battle(on: bool) -> void:
	create_tween().tween_property(_music, "volume_db", -20.0 if on else -14.0, 1.0)
