extends PanelContainer

## Settings card shared by the title screen and the pause menu. Changes apply right away
## and are saved when the panel closes.

signal closed

const Style = preload("res://Scripts/ui/menu_style.gd")

var volume := HSlider.new()
var volume_value := Style.label("", 18, false, 0.7)
var look := HSlider.new()
var look_value := Style.label("", 18, false, 0.7)
var grass := HSlider.new()
var grass_value := Style.label("", 18, false, 0.7)
var fullscreen := Button.new()
var quality_buttons := {}


func _ready() -> void:
	add_theme_stylebox_override("panel", Style.box(Style.PANEL, 18))
	set_anchors_and_offsets_preset(PRESET_CENTER)
	grow_horizontal = GROW_DIRECTION_BOTH
	grow_vertical = GROW_DIRECTION_BOTH
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 18)
	add_child(column)
	column.add_child(Style.label("Settings", 34, true))

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 32)
	grid.add_theme_constant_override("v_separation", 22)
	column.add_child(grid)

	_slider(volume, 0.0, 1.0, Settings.volume, func(v): Settings.volume = v)
	_row(grid, "Volume", _with_value(volume, volume_value))
	_slider(look, 0.25, 2.0, Settings.look_sensitivity, func(v): Settings.look_sensitivity = v)
	_row(grid, "Look sensitivity", _with_value(look, look_value))

	_slider(grass, 0.0, 1.0, Settings.grass_amount, func(v): Settings.grass_amount = v)
	_row(grid, "Grass density", _with_value(grass, grass_value))

	fullscreen.toggle_mode = true
	fullscreen.button_pressed = Settings.fullscreen
	fullscreen.custom_minimum_size = Vector2(110, 44)
	fullscreen.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	fullscreen.add_theme_font_override("font", Style.BOLD)
	Style.style_button(fullscreen)
	fullscreen.toggled.connect(func(on):
		Settings.fullscreen = on
		Settings.apply()
		_refresh())
	_row(grid, "Fullscreen", fullscreen)

	var presets := HBoxContainer.new()
	presets.add_theme_constant_override("separation", 8)
	var group := ButtonGroup.new()
	for key in ["low", "medium", "high"]:
		var b := Button.new()
		b.text = key.capitalize()
		b.toggle_mode = true
		b.button_group = group
		b.custom_minimum_size = Vector2(110, 44)
		b.add_theme_font_override("font", Style.BOLD)
		Style.style_button(b)
		b.button_pressed = Settings.quality == key
		b.pressed.connect(func():
			Settings.quality = key
			Settings.apply())
		presets.add_child(b)
		quality_buttons[key] = b
	_row(grid, "Graphics", presets)

	var language := OptionButton.new()
	language.custom_minimum_size = Vector2(220, 44)
	language.add_theme_font_override("font", Style.BOLD)
	Style.style_button(language)
	var codes := [""] + Settings.LANGUAGES.keys()
	language.add_item("Auto")
	for code in Settings.LANGUAGES:
		language.add_item(Settings.LANGUAGES[code])
	language.selected = codes.find(Settings.language)
	language.item_selected.connect(func(i):
		Settings.language = codes[i]
		Settings.apply())
	_row(grid, "Language", language)
	grid.add_child(Control.new())
	grid.add_child(Style.label("Grass amount changes the next time the map loads", 15, false, 0.55))

	var back := Style.button("Back", close)
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	back.custom_minimum_size.x = 160
	column.add_child(back)
	_refresh()
	hide()


func open() -> void:
	show()
	volume.grab_focus()


func close() -> void:
	if not visible:
		return
	hide()
	Settings.save()
	closed.emit()


func _slider(s: HSlider, lo: float, hi: float, value: float, on_change: Callable) -> void:
	s.min_value = lo
	s.max_value = hi
	s.step = 0.05
	s.value = value
	s.custom_minimum_size = Vector2(300, 24)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Style.style_slider(s)
	s.value_changed.connect(func(v):
		on_change.call(v)
		Settings.apply()
		_refresh())


func _with_value(s: HSlider, value_label: Label) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	row.add_child(s)
	value_label.custom_minimum_size.x = 64
	row.add_child(value_label)
	return row


func _row(grid: GridContainer, title: String, control: Control) -> void:
	var l := Style.label(title, 20, false, 0.85)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	grid.add_child(l)
	grid.add_child(control)


func _refresh() -> void:
	volume_value.text = "%d%%" % roundi(Settings.volume * 100)
	look_value.text = "%.2fx" % Settings.look_sensitivity
	grass_value.text = "%d%%" % roundi(Settings.grass_amount * 100)
	fullscreen.text = "On" if Settings.fullscreen else "Off"
