extends Control

## Day dial: a 24 hour ring colored like the sky, with the sun or moon riding around it.
## Midnight is at the bottom and noon at the top. Drag around the ring to change the time.

## Real-world minutes for one in-game day when fast-forwarding
const FAST_MINUTES_PER_DAY = 0.5
## In-game hours the D-pad moves the time per second while held
const SCRUB_HOURS_PER_SECOND = 3.0
const RADIUS = 78.0
const RING = 8.0
const CENTER_Y = 100.0
const SEGMENTS = 96
const PANEL = Color(0.07, 0.09, 0.13, 0.78)
const ACCENT = Color(1.0, 0.78, 0.35)
const BOLD = preload("res://Assets/UI/fonts/outfit-600.woff2")
const LIGHT = preload("res://Assets/UI/fonts/outfit-300.woff2")
const SUN = preload("res://Assets/UI/weather/clear-day.svg")
const MOON = preload("res://Assets/UI/weather/clear-night.svg")
const PERIODS = [[5.0, "Night"], [8.0, "Dawn"], [12.0, "Morning"], [17.0, "Afternoon"], [20.0, "Evening"], [24.0, "Night"]]

var sky: Sky3D
var normal_minutes_per_day: float
## Time the dial shows. It glides toward the real time so the sun moves smoothly.
var display_time := 0.0
var dragging := false
var hover := 0.0
var sky_colors := Gradient.new()


func _ready() -> void:
	anchor_left = 1.0
	anchor_right = 1.0
	offset_left = -236.0
	offset_right = -16.0
	offset_top = 16.0
	offset_bottom = 290.0
	mouse_filter = MOUSE_FILTER_PASS
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	sky_colors.offsets = PackedFloat32Array([0.0, 5.0 / 24, 6.5 / 24, 9.0 / 24, 15.0 / 24, 18.0 / 24, 19.5 / 24, 21.0 / 24, 1.0])
	sky_colors.colors = PackedColorArray([
		Color(0.06, 0.08, 0.2), Color(0.12, 0.12, 0.3), Color(1.0, 0.55, 0.35), Color(0.45, 0.72, 1.0),
		Color(0.4, 0.68, 1.0), Color(1.0, 0.5, 0.3), Color(0.35, 0.18, 0.42), Color(0.06, 0.08, 0.2), Color(0.06, 0.08, 0.2)])

	normal_minutes_per_day = sky.minutes_per_day
	display_time = sky.current_time
	_make_buttons()

	# Slide in from the right on start. Animates the offsets, not position, so it still lands
	# in the corner if the dial moves to a different-sized viewport (the VR HUD) mid-slide.
	modulate.a = 0.0
	offset_left += 60.0
	offset_right += 60.0
	var intro := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	intro.tween_property(self, "modulate:a", 1.0, 0.6).set_delay(0.3)
	intro.tween_property(self, "offset_left", offset_left - 60.0, 0.7).set_delay(0.3)
	intro.tween_property(self, "offset_right", offset_right - 60.0, 0.7).set_delay(0.3)


func _make_buttons() -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	row.position = Vector2(0, CENTER_Y + RADIUS + 32.0)
	row.size = Vector2(size.x, 36)
	add_child(row)
	var group := ButtonGroup.new()
	var pause := _button(preload("res://Assets/UI/icons/pause.svg"), group, func(): sky.game_time_enabled = false)
	var play := _button(preload("res://Assets/UI/icons/play_arrow.svg"), group, func(): _set_speed(normal_minutes_per_day))
	var fast := _button(preload("res://Assets/UI/icons/fast_forward.svg"), group, func(): _set_speed(FAST_MINUTES_PER_DAY))
	for b in [pause, play, fast]:
		row.add_child(b)
	(play if sky.game_time_enabled else pause).button_pressed = true


func _button(icon: Texture2D, group: ButtonGroup, on_press: Callable) -> Button:
	var b := Button.new()
	b.icon = icon
	b.toggle_mode = true
	b.button_group = group
	b.focus_mode = FOCUS_NONE
	b.custom_minimum_size = Vector2(54, 34)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.add_theme_constant_override("icon_max_width", 22)
	b.add_theme_stylebox_override("normal", _style(PANEL))
	b.add_theme_stylebox_override("hover", _style(PANEL.lightened(0.15)))
	b.add_theme_stylebox_override("pressed", _style(ACCENT))
	b.add_theme_stylebox_override("hover_pressed", _style(ACCENT.lightened(0.15)))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_color_override("icon_normal_color", Color(1, 1, 1, 0.8))
	b.add_theme_color_override("icon_hover_color", Color.WHITE)
	b.add_theme_color_override("icon_pressed_color", Color(0.12, 0.1, 0.08))
	b.add_theme_color_override("icon_hover_pressed_color", Color(0.12, 0.1, 0.08))
	b.pressed.connect(on_press)
	return b


func _style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(17)
	style.anti_aliasing = true
	return style


func _set_speed(minutes_per_day: float) -> void:
	sky.minutes_per_day = minutes_per_day
	sky.game_time_enabled = true


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		dragging = event.pressed and _over_ring(event.position)
		if dragging:
			_drag_to(event.position)
			accept_event()
	elif event is InputEventMouseMotion and dragging:
		_drag_to(event.position)
		accept_event()


func _over_ring(pos: Vector2) -> bool:
	return pos.distance_to(_center()) < RADIUS + 20.0


func _drag_to(pos: Vector2) -> void:
	var angle := (pos - _center()).angle()
	sky.current_time = wrapf((angle - PI / 2) / TAU * 24.0, 0.0, 24.0)
	display_time = sky.current_time


func _process(delta: float) -> void:
	var scrub := Input.get_axis("time_back", "time_forward")
	if scrub != 0.0:
		sky.current_time = wrapf(sky.current_time + scrub * SCRUB_HOURS_PER_SECOND * delta, 0.0, 24.0)
	var diff := wrapf(sky.current_time - display_time, -12.0, 12.0)
	display_time = wrapf(display_time + diff * minf(1.0, delta * 10.0), 0.0, 24.0)
	var target := 1.0 if dragging or _over_ring(get_local_mouse_position()) else 0.0
	hover = lerpf(hover, target, minf(1.0, delta * 12.0))
	queue_redraw()


func _center() -> Vector2:
	return Vector2(size.x / 2, CENTER_Y)


func _angle(hour: float) -> float:
	return PI / 2 + hour / 24.0 * TAU


func _draw() -> void:
	var c := _center()
	var sky_now := sky_colors.sample(display_time / 24.0)
	draw_circle(c, RADIUS + 20.0, PANEL, true, -1.0, true)
	draw_circle(c, RADIUS - RING, Color(sky_now.darkened(0.6), 0.9), true, -1.0, true)

	# Ring colored by the sky through the day
	var w := RING + hover * 4.0
	for i in SEGMENTS:
		var h0 := 24.0 * i / SEGMENTS
		var h1 := 24.0 * (i + 1) / SEGMENTS
		var d0 := Vector2.from_angle(_angle(h0))
		var d1 := Vector2.from_angle(_angle(h1))
		var col0 := sky_colors.sample(h0 / 24.0)
		var col1 := sky_colors.sample(h1 / 24.0)
		draw_polygon(
			PackedVector2Array([c + d0 * (RADIUS - w / 2), c + d0 * (RADIUS + w / 2), c + d1 * (RADIUS + w / 2), c + d1 * (RADIUS - w / 2)]),
			PackedColorArray([col0, col0, col1, col1]))
	draw_arc(c, RADIUS + w / 2, 0.0, TAU, SEGMENTS, Color(1, 1, 1, 0.12), 1.0, true)
	draw_arc(c, RADIUS - w / 2, 0.0, TAU, SEGMENTS, Color(1, 1, 1, 0.12), 1.0, true)

	# Hour ticks, longer every six hours
	for hour in 24:
		var dir := Vector2.from_angle(_angle(hour))
		var major := hour % 6 == 0
		var r0 := RADIUS + w / 2 + 3.0
		draw_line(c + dir * r0, c + dir * (r0 + (6.0 if major else 3.0)), Color(1, 1, 1, 0.55 if major else 0.25), 1.5 if major else 1.0, true)

	# Sun by day, moon by night, with a soft glow
	var pos := c + Vector2.from_angle(_angle(display_time)) * RADIUS
	var day := display_time >= 6.0 and display_time < 18.0
	var glow := Color(1.0, 0.85, 0.4) if day else Color(0.7, 0.8, 1.0)
	draw_circle(pos, 24.0 + hover * 4.0, Color(glow, 0.15), true, -1.0, true)
	draw_circle(pos, 16.0, Color(glow, 0.3), true, -1.0, true)
	var icon := 56.0 + hover * 8.0
	draw_texture_rect(SUN if day else MOON, Rect2(pos - Vector2(icon, icon) / 2, Vector2(icon, icon)), false)

	var minutes := int(display_time * 60.0) % 1440
	draw_string(BOLD, c + Vector2(-RADIUS, 10), "%02d:%02d" % [minutes / 60, minutes % 60], HORIZONTAL_ALIGNMENT_CENTER, RADIUS * 2, 34)
	draw_string(LIGHT, c + Vector2(-RADIUS, 32), tr(_period(display_time)), HORIZONTAL_ALIGNMENT_CENTER, RADIUS * 2, 15, Color(1, 1, 1, 0.7))
	draw_style_box(_style(PANEL), Rect2(size.x / 2 - 85, size.y - 28, 170, 26))
	draw_string(LIGHT, Vector2(0, size.y - 10), tr("Hold TAB for weather"), HORIZONTAL_ALIGNMENT_CENTER, size.x, 14, Color(1, 1, 1, 0.8))


func _period(hour: float) -> String:
	for p in PERIODS:
		if hour < p[0]:
			return p[1]
	return ""
