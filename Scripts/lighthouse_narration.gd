extends Area3D

## Audio guide by the lighthouse door. Standing here shows a prompt, and pressing E plays the
## narration with subtitles. Walking away fades it out.

const NARRATION = preload("res://Assets/Audio/narration/lighthouse.mp3")
const BOLD = preload("res://Assets/UI/fonts/outfit-600.woff2")
const LIGHT = preload("res://Assets/UI/fonts/outfit-300.woff2")
const PANEL = Color(0.07, 0.09, 0.13, 0.78)
const ACCENT = Color(1.0, 0.78, 0.35)
## Seconds to fade out after the player leaves
const FADE = 1.5
## Start time in seconds and text of each subtitle line, from the Edge TTS subtitle file
const LINES = [
	[0.05, "Welcome to Lighthouse Point in Santa Cruz, California."],
	[3.64, "The first lighthouse here was a wooden keeper's house with a tower on its roof, first lit in 1870."],
	[10.33, "Laura Hecox took over from her father in 1883 and kept the light for thirty-three years."],
	[16.16, "That old lighthouse was torn down in 1948."],
	[19.56, "In 1965, an eighteen-year-old named Mark Abbott drowned while bodysurfing a few miles from here, and his parents built this red brick lighthouse in his memory."],
	[29.41, "It was finished in 1967."],
	[31.76, "Since 1986 it has housed the Santa Cruz Surfing Museum, the first surfing museum in the world."],
	[38.23, "Just offshore is Steamer Lane, one of the best-known surf breaks in California."],
]

var audio := AudioStreamPlayer.new()
var prompt := Label.new()
var prompt_panel := PanelContainer.new()
var subtitle := Label.new()
var subtitle_panel := PanelContainer.new()
var inside := false
var fade: Tween


func _ready() -> void:
	audio.stream = NARRATION
	audio.finished.connect(_stopped)
	add_child(audio)
	_make_ui()
	body_entered.connect(func(body): if body is CharacterBody3D: _set_inside(true))
	body_exited.connect(func(body): if body is CharacterBody3D: _set_inside(false))


func _make_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL
	style.set_corner_radius_all(10)
	style.set_content_margin_all(14)

	prompt.add_theme_font_override("font", BOLD)
	prompt.add_theme_font_size_override("font_size", 20)
	prompt.add_theme_color_override("font_color", ACCENT)
	prompt_panel.add_theme_stylebox_override("panel", style)
	prompt_panel.add_child(prompt)
	layer.add_child(prompt_panel)

	subtitle.add_theme_font_override("font", LIGHT)
	subtitle.add_theme_font_size_override("font_size", 24)
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.custom_minimum_size.x = 820
	subtitle_panel.add_theme_stylebox_override("panel", style)
	subtitle_panel.add_child(subtitle)
	layer.add_child(subtitle_panel)

	for panel in [prompt_panel, subtitle_panel]:
		panel.visible = false
		panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	subtitle_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 40)


func _process(_delta: float) -> void:
	if not audio.playing:
		return
	var t := audio.get_playback_position()
	for line in LINES:
		if t >= line[0]:
			subtitle.text = line[1]
	subtitle_panel.visible = true


func _unhandled_input(event: InputEvent) -> void:
	if not inside or not event.is_action_pressed("interact"):
		return
	if audio.playing and fade == null:
		audio.stop()
		_stopped()
	else:
		_play()
	get_viewport().set_input_as_handled()


func _play() -> void:
	if fade:
		fade.kill()
		fade = null
	audio.volume_db = 0.0
	audio.play()
	_update_prompt()


func _stopped() -> void:
	fade = null
	audio.volume_db = 0.0
	subtitle_panel.visible = false
	_update_prompt()


func _set_inside(value: bool) -> void:
	inside = value
	if not inside and audio.playing:
		fade = create_tween()
		fade.tween_property(audio, "volume_db", -40.0, FADE)
		fade.tween_callback(func():
			audio.stop()
			_stopped())
	_update_prompt()


func _update_prompt() -> void:
	prompt_panel.visible = inside
	prompt.text = "E   Stop narration" if audio.playing and fade == null else "E   Hear about the lighthouse"
	prompt_panel.reset_size()
	prompt_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 170)
