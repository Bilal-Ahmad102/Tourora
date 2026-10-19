extends Control

## Title screen shown after login and from the pause menu: Play, Settings, Log out, Quit.

const Style = preload("res://Scripts/ui/menu_style.gd")
const SettingsPanel = preload("res://Scripts/ui/settings_panel.gd")
const GAME = "res://Scenes/lighthouse_point.tscn"
const LOGIN = "res://Main.tscn"

var buttons := VBoxContainer.new()
var settings := SettingsPanel.new()
var play: Button


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	set_anchors_preset(PRESET_FULL_RECT)

	var background := TextureRect.new()
	background.texture = preload("res://Assets/UI/menu_background.jpg")
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	background.set_anchors_preset(PRESET_FULL_RECT)
	add_child(background)

	# Darkens the left side so the title and buttons stay readable
	var shade := TextureRect.new()
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color(0.02, 0.03, 0.06, 0.85), Color(0.02, 0.03, 0.06, 0.0)])
	var shade_texture := GradientTexture2D.new()
	shade_texture.gradient = gradient
	shade_texture.fill_to = Vector2(1, 0)
	shade.texture = shade_texture
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.set_anchors_preset(PRESET_LEFT_WIDE)
	shade.anchor_right = 0.6
	add_child(shade)

	var column := VBoxContainer.new()
	column.set_anchors_preset(PRESET_CENTER_LEFT)
	column.position = Vector2(96, -220)
	column.add_theme_constant_override("separation", 6)
	add_child(column)
	column.add_child(Style.label("Lighthouse Point", 64, true))
	column.add_child(Style.label("Santa Cruz, California", 24, false, 0.7))
	var gap := Control.new()
	gap.custom_minimum_size.y = 40
	column.add_child(gap)

	buttons.add_theme_constant_override("separation", 12)
	column.add_child(buttons)
	play = Style.button("Play", _on_play)
	buttons.add_child(play)
	buttons.add_child(Style.button("Settings", _open_settings))
	buttons.add_child(Style.button("Log out", _on_log_out))
	buttons.add_child(Style.button("Quit", get_tree().quit))

	add_child(settings)
	settings.closed.connect(_close_settings)
	play.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if settings.visible and event.is_action_pressed("ui_cancel"):
		settings.close()
		get_viewport().set_input_as_handled()


func _open_settings() -> void:
	buttons.get_parent().hide()
	settings.open()


func _close_settings() -> void:
	buttons.get_parent().show()
	buttons.get_child(1).grab_focus()


func _on_play() -> void:
	play.text = "Loading..."
	play.disabled = true
	# Let the label redraw before the map loads and blocks for a moment
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().change_scene_to_file(GAME)


func _on_log_out() -> void:
	AuthManager.logout()
	get_tree().change_scene_to_file(LOGIN)
