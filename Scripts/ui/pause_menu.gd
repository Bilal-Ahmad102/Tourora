extends CanvasLayer

## Esc or the controller's Options button pauses the game: Resume, Settings, Main Menu, Quit.
## Pressing it again (or Circle / Esc in a submenu) goes back one step.

const Style = preload("res://Scripts/ui/menu_style.gd")
const SettingsPanel = preload("res://Scripts/ui/settings_panel.gd")
const MAIN_MENU = "res://Scenes/MainMenu.tscn"

## Its clock runs on wall time, so it is paused separately or it would jump ahead on resume
@export var sky: Sky3D

var root := Control.new()
var card := PanelContainer.new()
var settings := SettingsPanel.new()
var resume: Button
## Likes the map being toured (FR1.7). Hidden for guests.
var like: Button
var previous_mouse_mode := Input.MOUSE_MODE_CAPTURED


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.5)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)

	card.add_theme_stylebox_override("panel", Style.box(Style.PANEL, 18))
	card.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card.grow_vertical = Control.GROW_DIRECTION_BOTH
	root.add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	card.add_child(column)
	column.add_child(Style.label("Paused", 34, true))
	resume = Style.button("Resume", close)
	column.add_child(resume)
	column.add_child(Style.button("Settings", _open_settings))
	like = Style.button("Like", func(): Analytics.toggle_like(Analytics.destination))
	column.add_child(like)
	Analytics.like_changed.connect(func(_d, _l): _update_like())
	column.add_child(Style.button("Main Menu", _to_main_menu))
	column.add_child(Style.button("Quit", _quit))

	root.add_child(settings)
	settings.closed.connect(_close_settings)
	root.hide()


func _input(event: InputEvent) -> void:
	if not (event.is_action_pressed("pause") or (root.visible and event.is_action_pressed("ui_cancel"))):
		return
	if settings.visible:
		settings.close()
	elif root.visible:
		close()
	else:
		open()
	get_viewport().set_input_as_handled()


func open() -> void:
	previous_mouse_mode = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true
	sky.pause()
	root.show()
	card.show()
	_update_like()
	resume.grab_focus()


func close() -> void:
	settings.close()
	root.hide()
	get_tree().paused = false
	sky.resume()
	Input.mouse_mode = previous_mouse_mode


func _open_settings() -> void:
	card.hide()
	settings.open()


func _close_settings() -> void:
	card.show()
	card.get_child(0).get_child(2).grab_focus()


func _update_like() -> void:
	like.visible = AuthManager.is_logged_in() and Analytics.destination != ""
	like.text = tr("Liked") + "  ♥" if Analytics.is_liked(Analytics.destination) else tr("Like") + "  ♡"


func _quit() -> void:
	Analytics.end_session(false)
	get_tree().quit()


func _to_main_menu() -> void:
	Analytics.end_session()
	get_tree().paused = false
	get_tree().change_scene_to_file(MAIN_MENU)
