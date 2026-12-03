class_name GameSettings
extends RefCounted
## Player settings shared by the title screen, the pause menu and the shift: volumes per bus,
## CRT overlay strength, screen shake, terminal text size and the softened scares mode.
## Stored in user://menu_settings.cfg next to the language (see GameLocale). Every setter applies
## at once; nodes that draw with a setting join a group and get a call when it changes:
## CRT_GROUP nodes carry a crt.gdshader material, DISPLAY_GROUP nodes answer apply_display_settings().

const PATH := "user://menu_settings.cfg"
const CRT_GROUP := &"crt_overlay"
const DISPLAY_GROUP := &"display_settings"
## Audio buses in the order the settings list shows them: [bus, settings key, English label].
const VOLUMES: Array[Array] = [
	[&"Music", "music", "Music"],
	[&"Ambience", "ambience", "Ambience"],
	[&"Effects", "effects", "Effects"],
	[&"Voices", "voices", "Voices"],
]
const DEFAULTS := {
	"audio": {"music": 0.32, "ambience": 0.13, "effects": 0.38, "voices": 0.38, "notification_sounds": true},
	"display": {"crt": 1.0, "shake": 1.0, "text_scale": 1.0},
	"accessibility": {"soften_scares": false, "tutorial": true},
	"developer": {"mode": false},
}
## Text size steps for the terminal: [scale, English label].
const TEXT_SCALES: Array[Array] = [[1.0, "Normal"], [1.15, "Large"], [1.3, "Extra large"]]
## How much quieter (dB) and calmer (motion, flashes) a scare plays with soften_scares on.
const SOFT_SCARE_DB := -9.0
const SOFT_SCARE_MOTION := 0.35

static var file := ConfigFile.new()
static var _loaded := false


## Loads the settings file once per run (later calls keep the in-memory values) and applies audio.
static func load_settings(force: bool = false) -> ConfigFile:
	if _loaded and not force:
		return file
	file = ConfigFile.new()
	file.load(PATH)
	_loaded = true
	apply_audio()
	return file


static func save() -> Error:
	DirAccess.make_dir_recursive_absolute(OS.get_user_data_dir())
	var error := file.save(PATH)
	if error != OK:
		push_warning("Could not save settings: %s" % error_string(error))
	return error


static func value(section: String, key: String) -> Variant:
	var fallback: Variant = DEFAULTS.get(section, {}).get(key)
	return file.get_value(section, key, fallback)


static func set_value(section: String, key: String, new_value: Variant) -> void:
	file.set_value(section, key, new_value)
	match section:
		"audio":
			apply_audio()
		"display", "accessibility":
			apply_display()


# --- Audio --------------------------------------------------------------------------------------

static func volume(key: String) -> float:
	return clampf(float(value("audio", key)), 0.0, 1.0)


static func set_volume(key: String, level: float) -> void:
	set_value("audio", key, clampf(level, 0.0, 1.0))


static func apply_audio() -> void:
	for entry in VOLUMES:
		var bus := AudioServer.get_bus_index(entry[0])
		if bus < 0:
			continue
		var level := volume(entry[1])
		AudioServer.set_bus_mute(bus, is_zero_approx(level))
		AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(level, 0.001)))


## Chime for new messages and notifications (on by default; players can turn it off).
static func notification_sounds() -> bool:
	return bool(value("audio", "notification_sounds"))


# --- Display ------------------------------------------------------------------------------------

## 0 = clean picture, 1 = the full CRT grain, scanlines and tracking band.
static func crt_strength() -> float:
	return clampf(float(value("display", "crt")), 0.0, 1.0)


## 0 = no camera shake or rolling tracking band, 1 = full.
static func shake_strength() -> float:
	return clampf(float(value("display", "shake")), 0.0, 1.0)


static func text_scale() -> float:
	return clampf(float(value("display", "text_scale")), TEXT_SCALES[0][0], TEXT_SCALES[-1][0])


static func text_scale_index() -> int:
	var best := 0
	for index in TEXT_SCALES.size():
		if absf(TEXT_SCALES[index][0] - text_scale()) < absf(TEXT_SCALES[best][0] - text_scale()):
			best = index
	return best


## A terminal font size scaled by the text size setting.
static func font(size: int) -> int:
	return roundi(size * text_scale())


## Developer tools (F6 lab, Start menu entry) in a release build; off by default, never for players.
static func developer_mode() -> bool:
	return bool(value("developer", "mode"))


static func soften_scares() -> bool:
	return bool(value("accessibility", "soften_scares"))


static func tutorial_enabled() -> bool:
	return bool(value("accessibility", "tutorial"))


## Volume of a scare sound, quieter in the softened mode.
static func scare_db(level: float) -> float:
	return level + (SOFT_SCARE_DB if soften_scares() else 0.0)


## Strength of a scare's motion, flash or picture tear, calmer in the softened mode.
static func scare_motion(amount: float) -> float:
	return amount * (SOFT_SCARE_MOTION if soften_scares() else 1.0)


## Pushes the CRT and shake values into every overlay and tells DISPLAY_GROUP nodes to refresh.
static func apply_display() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	for overlay in tree.get_nodes_in_group(CRT_GROUP):
		apply_crt(overlay as CanvasItem)
	tree.call_group(DISPLAY_GROUP, "apply_display_settings")


static func apply_crt(overlay: CanvasItem) -> void:
	var material := overlay.material as ShaderMaterial if overlay != null else null
	if material == null:
		return
	material.set_shader_parameter("strength", crt_strength())
	material.set_shader_parameter("tracking_strength", shake_strength())


## Registers a node whose material uses crt.gdshader and applies the current values to it.
static func track_crt(overlay: CanvasItem) -> void:
	if not overlay.is_in_group(CRT_GROUP):
		overlay.add_to_group(CRT_GROUP)
	apply_crt(overlay)


static func reset() -> void:
	for section: String in DEFAULTS:
		for key: String in DEFAULTS[section]:
			file.set_value(section, key, DEFAULTS[section][key])
	for action: Array in KeyBindings.ACTIONS:
		file.set_value(KeyBindings.SECTION, action[0], int(action[2]))
	apply_audio()
	apply_display()
