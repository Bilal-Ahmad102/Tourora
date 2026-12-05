extends Area3D

## Point of interest with an audio guide (Module 13). Standing in the area shows a prompt, and
## pressing E plays the narration with subtitles. Walking away fades it out. A floating marker
## shows where it is. Audio, prompt and subtitles come from Scripts/narrations.gd under poi_id.

const Narrations = preload("res://Scripts/narrations.gd")
const BOLD = preload("res://Assets/UI/fonts/outfit-600.woff2")
const LIGHT = preload("res://Assets/UI/fonts/outfit-300.woff2")
const PANEL = Color(0.07, 0.09, 0.13, 0.78)
const ACCENT = Color(1.0, 0.78, 0.35)
## Seconds to fade out after the player leaves
const FADE = 1.5

## Key in Narrations.DATA, also the POI id sent to analytics
@export var poi_id := "lighthouse"
## Metres above this node for the floating "Audio guide" marker; 0 hides it
@export var marker_height := 4.2

var audio := AudioStreamPlayer.new()
var prompt := Label.new()
var prompt_panel := PanelContainer.new()
var subtitle := Label.new()
var subtitle_panel := PanelContainer.new()
var inside := false
var fade: Tween
var data: Dictionary


func _ready() -> void:
	data = Narrations.DATA[poi_id]
	audio.stream = load(data.audio)
	audio.finished.connect(_stopped)
	add_child(audio)
	_make_ui()
	if marker_height > 0.0:
		_make_marker()
	body_entered.connect(func(body): if body is CharacterBody3D: _set_inside(true))
	body_exited.connect(func(body): if body is CharacterBody3D: _set_inside(false))


func _make_marker() -> void:
	var marker := Label3D.new()
	marker.text = "♪  " + tr("Audio guide")
	marker.font = BOLD
	marker.font_size = 96
	marker.pixel_size = 0.006
	marker.modulate = ACCENT
	marker.outline_size = 20
	marker.outline_modulate = Color(0.05, 0.04, 0.02, 0.9)
	marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	# Opaque, so a bright sky behind it does not wash the colour out
	marker.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	marker.position.y = marker_height
	add_child(marker)
	# Bobs gently so it reads as something to walk to
	var bob := create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	bob.tween_property(marker, "position:y", marker_height + 0.15, 1.2)
	bob.tween_property(marker, "position:y", marker_height, 1.2)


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
	for line in data.lines:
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
	if inside:
		Analytics.visit_poi(poi_id)
	if not inside and audio.playing:
		fade = create_tween()
		fade.tween_property(audio, "volume_db", -40.0, FADE)
		fade.tween_callback(func():
			audio.stop()
			_stopped())
	_update_prompt()


func _update_prompt() -> void:
	prompt_panel.visible = inside
	prompt.text = "E   Stop narration" if audio.playing and fade == null else data.prompt
	prompt_panel.reset_size()
	prompt_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 170)
