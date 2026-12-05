extends Control

## Title screen shown after login and from the pause menu: Play, Settings, Log out, Quit.
## Play opens a picker with one picture card per map.

const Style = preload("res://Scripts/ui/menu_style.gd")
const SettingsPanel = preload("res://Scripts/ui/settings_panel.gd")
const AnalyticsReport = preload("res://Scripts/ui/analytics_report.gd")
## id is the destination id the analytics backend knows (backend/src/config/constants.ts)
const MAPS = [
	{"id": "lighthouse_point", "name": "Lighthouse Point", "scene": "res://Scenes/lighthouse_point.tscn", "picture": "res://Assets/UI/menu_background.jpg"},
	{"id": "bistro", "name": "Bistro", "scene": "res://Scenes/bistro.tscn", "picture": "res://Assets/UI/map_bistro.jpg"},
	{"id": "babusar_top", "name": "Babusar Top", "scene": "res://Scenes/babusar_top.tscn", "picture": "res://Assets/UI/map_babusar.jpg"},
	{"id": "deosai", "name": "Deosai", "scene": "res://Scenes/deosai.tscn", "picture": "res://Assets/UI/map_deosai.jpg"},
]
const LOGIN = "res://Main.tscn"

var buttons := VBoxContainer.new()
var settings := SettingsPanel.new()
var report := AnalyticsReport.new()
var picker := VBoxContainer.new()
var cards := HBoxContainer.new()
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
	if AuthManager.current_user.get("role") == "ADMIN":
		buttons.add_child(Style.button("Analytics", _open_report))
	buttons.add_child(Style.button("Log out" if AuthManager.is_logged_in() else "Sign in", _on_log_out))
	buttons.add_child(Style.button("Quit", get_tree().quit))

	add_child(settings)
	settings.closed.connect(_close_settings)
	add_child(report)
	report.closed.connect(_close_settings)

	picker.set_anchors_preset(PRESET_CENTER)
	picker.grow_horizontal = GROW_DIRECTION_BOTH
	picker.grow_vertical = GROW_DIRECTION_BOTH
	picker.add_theme_constant_override("separation", 24)
	add_child(picker)
	picker.add_child(Style.label("Choose a map", 34, true))
	cards.add_theme_constant_override("separation", 24)
	picker.add_child(cards)
	for map in MAPS:
		var card := Button.new()
		card.custom_minimum_size = Vector2(256, 176)
		Style.style_button(card)
		card.name = map.id
		card.pressed.connect(_load_map.bind(map, card))
		var content := VBoxContainer.new()
		content.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		content.offset_left = 14
		content.offset_top = 14
		content.offset_right = -14
		content.offset_bottom = -10
		content.mouse_filter = MOUSE_FILTER_IGNORE
		card.add_child(content)
		var picture := TextureRect.new()
		picture.texture = load(map.picture)
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		picture.size_flags_vertical = SIZE_EXPAND_FILL
		picture.mouse_filter = MOUSE_FILTER_IGNORE
		content.add_child(picture)
		var title := Style.label(map.name, 22, true)
		title.mouse_filter = MOUSE_FILTER_IGNORE
		content.add_child(title)
		# Shown on the top recommendation (FR6.3)
		var badge := Style.label("Recommended", 15, true)
		badge.add_theme_color_override("font_color", Style.ACCENT)
		badge.position = Vector2(22, 20)
		badge.mouse_filter = MOUSE_FILTER_IGNORE
		badge.hide()
		card.add_child(badge)
		cards.add_child(card)
	Analytics.recommendations_changed.connect(_order_cards)
	_order_cards()
	Analytics.fetch_recommendations()
	var back := Style.button("Back", _close_picker)
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	back.custom_minimum_size.x = 160
	picker.add_child(back)
	picker.hide()
	play.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	if settings.visible:
		settings.close()
	elif report.visible:
		report.close()
	elif picker.visible:
		_close_picker()
	else:
		return
	get_viewport().set_input_as_handled()


func _open_settings() -> void:
	buttons.get_parent().hide()
	settings.open()


func _open_report() -> void:
	buttons.get_parent().hide()
	report.open()


func _close_settings() -> void:
	buttons.get_parent().show()
	buttons.get_child(1).grab_focus()


func _on_play() -> void:
	buttons.get_parent().hide()
	picker.show()
	cards.get_child(0).grab_focus()


func _close_picker() -> void:
	picker.hide()
	buttons.get_parent().show()
	play.grab_focus()


## Puts the cards in the user's recommendation order and marks the first one.
func _order_cards() -> void:
	for i in Analytics.recommended.size():
		var card := cards.get_node_or_null(NodePath(Analytics.recommended[i]))
		if card:
			cards.move_child(card, i)
	for card in cards.get_children():
		card.get_child(1).visible = not Analytics.recommended.is_empty() and card.name == Analytics.recommended[0]


func _load_map(map: Dictionary, card: Button) -> void:
	var scene: String = map.scene
	Analytics.start_session(map.id)
	card.get_child(0).get_child(1).text = "Loading..."
	for c in cards.get_children():
		c.disabled = true
	# Let the label redraw before the map loads and blocks for a moment
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().change_scene_to_file(scene)


func _on_log_out() -> void:
	AuthManager.logout()
	get_tree().change_scene_to_file(LOGIN)
