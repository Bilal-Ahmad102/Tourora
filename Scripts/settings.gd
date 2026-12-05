extends Node

## Player settings: volume, look sensitivity and graphics. Saved to user://settings.cfg and to the
## player's account preferences, so they follow the player to another computer.

signal changed

const PATH = "user://settings.cfg"
## Render scale, MSAA, sun shadow filter and grass density for each quality preset.
## High is how the game looked before presets existed.
const QUALITY = {
	"low": {"scale": 0.75, "msaa": Viewport.MSAA_DISABLED, "shadows": RenderingServer.SHADOW_QUALITY_HARD, "grass": 0.5},
	"medium": {"scale": 1.0, "msaa": Viewport.MSAA_DISABLED, "shadows": RenderingServer.SHADOW_QUALITY_SOFT_LOW, "grass": 0.75},
	"high": {"scale": 1.0, "msaa": Viewport.MSAA_2X, "shadows": RenderingServer.SHADOW_QUALITY_SOFT_LOW, "grass": 1.0},
}

## 0 to 1
var volume := 1.0
## Multiplies mouse and right stick look speed
var look_sensitivity := 1.0
var fullscreen := false
## A key of QUALITY
var quality := "high"
## 0 to 1, how much of the full grass field is drawn on maps using GodotGrassField
var grass_amount := 1.0
## A key of LANGUAGES, or "" to follow the system language
var language := ""

## Locale code and the name shown for it in its own language
const LANGUAGES = {"en": "English", "fr": "Français", "es": "Español", "zh": "简体中文", "ja": "日本語"}


func _ready() -> void:
	var file := ConfigFile.new()
	if file.load(PATH) == OK:
		_from_dict(file.get_value("settings", "values", {}))
	apply()
	# The account's copy wins, since it may have been changed on another computer
	AuthManager.login_succeeded.connect(_from_account)
	AuthManager.session_restored.connect(_from_account)


func grass_density() -> float:
	return QUALITY[quality].grass


func apply() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(volume))
	var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != mode:
		DisplayServer.window_set_mode(mode)
	var preset: Dictionary = QUALITY[quality]
	var root := get_tree().root
	# FSR breaks headset rendering (black screen); VR scales with xr/openxr/render_target_size_multiplier.
	if not root.use_xr:
		root.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if preset.scale < 1.0 else Viewport.SCALING_3D_MODE_BILINEAR
		root.scaling_3d_scale = preset.scale
	root.msaa_3d = preset.msaa
	RenderingServer.directional_soft_shadow_filter_set_quality(preset.shadows)
	TranslationServer.set_locale(language if language != "" else OS.get_locale_language())
	changed.emit()


## Writes the settings to this computer and, when logged in, to the account
func save() -> void:
	var file := ConfigFile.new()
	file.set_value("settings", "values", _to_dict())
	file.save(PATH)
	if AuthManager.is_logged_in():
		AuthManager.update_preferences({"settings": _to_dict()})


func _from_account(user: Dictionary) -> void:
	var prefs = user.get("preferences")
	if prefs is Dictionary and prefs.get("settings") is Dictionary:
		_from_dict(prefs.settings)
		apply()
		var file := ConfigFile.new()
		file.set_value("settings", "values", _to_dict())
		file.save(PATH)


func _to_dict() -> Dictionary:
	return {"volume": volume, "look_sensitivity": look_sensitivity, "fullscreen": fullscreen, "quality": quality, "grass_amount": grass_amount, "language": language}


func _from_dict(values: Dictionary) -> void:
	volume = clampf(float(values.get("volume", volume)), 0.0, 1.0)
	look_sensitivity = clampf(float(values.get("look_sensitivity", look_sensitivity)), 0.25, 2.0)
	fullscreen = bool(values.get("fullscreen", fullscreen))
	grass_amount = clampf(float(values.get("grass_amount", grass_amount)), 0.0, 1.0)
	if values.get("language") == "" or LANGUAGES.has(values.get("language")):
		language = values.get("language")
	if QUALITY.has(values.get("quality")):
		quality = values.quality
