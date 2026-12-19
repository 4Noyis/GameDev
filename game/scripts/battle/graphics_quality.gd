class_name GraphicsQuality
extends RefCounted
## Graphics quality levels. "high" is the full look; lower levels trade the
## costliest effects (shadowed point lights, SSAO, MSAA) for frame rate, and
## every level caps how many pixels the 3D scene renders so that a big
## high-DPI window (a 5K/6K display) upscales with FSR instead of drawing
## every pixel. The choice is saved in user://settings.cfg.
##
## Dev override for measuring: `-- --quality=low` and
## `-- --gfx=ssao:0,msaa:0,lamp_shadows:0,army_shadows:1,sun_shadow:1,max_mp:2.1`.

const LEVELS := ["low", "medium", "high"]
const NAMES := {"low": "Düşük", "medium": "Orta", "high": "Yüksek"}
const DEFAULT := "high"
const SETTINGS := "user://settings.cfg"

## army_shadows: the two pools of light over the armies (unit shadows).
## lamp_shadows: torches, lamp stands and the fire pit.
## max_mp: megapixels the 3D scene may render; above that it upscales.
const PRESETS := {
	"high": {"sun_shadow": true, "army_shadows": true, "lamp_shadows": true, "ssao": true, "msaa": 2, "max_mp": 8.3},
	"medium": {"sun_shadow": true, "army_shadows": true, "lamp_shadows": false, "ssao": true, "msaa": 0, "max_mp": 3.7},
	"low": {"sun_shadow": false, "army_shadows": true, "lamp_shadows": false, "ssao": false, "msaa": 0, "max_mp": 2.1},
}


static func load_level() -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--quality="):
			var q := a.trim_prefix("--quality=")
			if q in LEVELS:
				return q
	var cf := ConfigFile.new()
	if cf.load(SETTINGS) == OK:
		var q: String = cf.get_value("graphics", "quality", DEFAULT)
		if q in LEVELS:
			return q
	return DEFAULT


static func save_level(level: String) -> void:
	var cf := ConfigFile.new()
	cf.load(SETTINGS)
	cf.set_value("graphics", "quality", level)
	cf.save(SETTINGS)


static func next_level(level: String) -> String:
	return LEVELS[(LEVELS.find(level) + 1) % LEVELS.size()]


static func settings_for(level: String) -> Dictionary:
	var s: Dictionary = PRESETS.get(level, PRESETS[DEFAULT]).duplicate()
	for a in OS.get_cmdline_user_args():
		if not a.begins_with("--gfx="):
			continue
		for pair in a.trim_prefix("--gfx=").split(","):
			var kv := pair.split(":")
			if kv.size() == 2 and s.has(kv[0]):
				var v = s[kv[0]]
				if v is bool:
					s[kv[0]] = kv[1] == "1"
				elif v is int:
					s[kv[0]] = int(kv[1])
				else:
					s[kv[0]] = float(kv[1])
	return s


## 3D render scale for a window of `pixels` so it draws at most `max_mp` megapixels.
static func scale_for(pixels: Vector2i, max_mp: float) -> float:
	var area := float(pixels.x) * float(pixels.y)
	if area <= 0.0:
		return 1.0
	return clampf(sqrt(max_mp * 1000000.0 / area), 0.25, 1.0)


static func apply_viewport(vp: Viewport, s: Dictionary) -> void:
	vp.msaa_3d = Viewport.MSAA_2X if s.msaa >= 2 else Viewport.MSAA_DISABLED
	var sc := scale_for(DisplayServer.window_get_size(), s.max_mp)
	vp.scaling_3d_scale = sc
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if sc < 0.999 else Viewport.SCALING_3D_MODE_BILINEAR
