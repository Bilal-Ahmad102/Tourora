extends Control

## Radial weather picker. Hold the weather_wheel key to open, point at a weather,
## then release the key or click to pick it.

signal picked(weather: String)

const ITEMS = [
	["sunny", "Sunny", preload("res://Assets/UI/weather/clear-day.svg")],
	["cloudy", "Cloudy", preload("res://Assets/UI/weather/cloudy.svg")],
	["rain", "Rain", preload("res://Assets/UI/weather/rain.svg")],
	["storm", "Storm", preload("res://Assets/UI/weather/thunderstorms-rain.svg")],
	["snow", "Snow", preload("res://Assets/UI/weather/snow.svg")],
	["windy", "Windy", preload("res://Assets/UI/weather/wind.svg")],
	["live", "Live", preload("res://Assets/UI/weather/thermometer.svg")],
]
const OUTER = 230.0
const INNER = 95.0
## Gap between segments in pixels
const GAP = 4.0
const ICON = 120.0
const STEPS = 24
const BASE = Color(0.07, 0.09, 0.13, 0.8)
const HOVER = Color(0.2, 0.25, 0.34, 0.92)
const ACCENT = Color(1.0, 0.78, 0.35)
const BOLD = preload("res://Assets/UI/fonts/outfit-600.woff2")
const LIGHT = preload("res://Assets/UI/fonts/outfit-300.woff2")

## Weather currently active, marked on the wheel
var current := ""
var is_open := false
var hovered := -1
## 0 = closed, 1 = open. Every part of the open/close animation reads from this.
var progress := 0.0
var hover_amount: Array[float] = []
var tween: Tween
var previous_mouse_mode := Input.MOUSE_MODE_VISIBLE
var whoosh := AudioStreamPlayer.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	hover_amount.resize(ITEMS.size())
	hover_amount.fill(0.0)
	whoosh.stream = preload("res://Assets/Audio/whoosh.ogg")
	whoosh.volume_db = -8.0
	add_child(whoosh)
	hide()


func open() -> void:
	if is_open:
		return
	is_open = true
	previous_mouse_mode = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	warp_mouse(size / 2)
	hovered = -1
	mouse_filter = MOUSE_FILTER_STOP
	show()
	_whoosh(1.15)
	_animate(1.0, 0.45)


func close(pick: bool) -> void:
	if not is_open:
		return
	is_open = false
	if pick and hovered >= 0:
		current = ITEMS[hovered][0]
		picked.emit(current)
	Input.mouse_mode = previous_mouse_mode
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_whoosh(0.8)
	_animate(0.0, 0.22).finished.connect(hide)


## Higher pitch on open, lower on close
func _whoosh(pitch: float) -> void:
	whoosh.pitch_scale = pitch
	whoosh.play()


func _animate(to: float, duration: float) -> Tween:
	if tween:
		tween.kill()
	tween = create_tween()
	tween.tween_property(self, "progress", to, duration)
	return tween


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		close(true)
		accept_event()


func _process(delta: float) -> void:
	if not visible:
		return
	if is_open:
		# Right stick moves the cursor onto a segment, so the pick stays after the stick is let go
		var stick := Input.get_vector("look_left", "look_right", "look_up", "look_down")
		if stick.length() > 0.5:
			warp_mouse(size / 2 + stick.normalized() * (INNER + OUTER) / 2)
		var offset := get_local_mouse_position() - size / 2
		var step := TAU / ITEMS.size()
		if offset.length() < INNER * 0.5:
			hovered = -1
		else:
			hovered = int(round(wrapf(offset.angle() + PI / 2, 0.0, TAU) / step)) % ITEMS.size()
	for i in ITEMS.size():
		hover_amount[i] = lerpf(hover_amount[i], 1.0 if i == hovered else 0.0, minf(1.0, delta * 14.0))
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.4 * progress))
	var center := size / 2
	var step := TAU / ITEMS.size()
	# The wheel spins into place while it opens
	var spin := (1.0 - progress) * -0.6
	for i in ITEMS.size():
		# Segments pop out one after another
		var p := clampf(progress * 1.6 - i * 0.1, 0.0, 1.0)
		if p == 0.0:
			continue
		var s := _back(p)
		var h := hover_amount[i]
		var mid := -PI / 2 + i * step + spin
		var dir := Vector2.from_angle(mid)
		var c := center + dir * h * 12.0
		var r0 := INNER * s
		var r1 := (OUTER + h * 10.0) * s
		var shape := _sector(c, r0, r1, mid - step / 2, mid + step / 2)
		draw_colored_polygon(shape, BASE.lerp(HOVER, h) * Color(1, 1, 1, p))
		shape.append(shape[0])
		draw_polyline(shape, Color(1, 1, 1, (0.1 + 0.5 * h) * p), 1.5, true)
		if ITEMS[i][0] == current:
			draw_arc(c, r1 + 8.0, mid - step / 2 + 0.08, mid + step / 2 - 0.08, STEPS, Color(ACCENT, p), 4.0, true)
		var icon := ICON * s * (1.0 + 0.2 * h)
		var icon_center := c + dir * (r0 + r1) / 2
		draw_texture_rect(ITEMS[i][2], Rect2(icon_center - Vector2(icon, icon) / 2, Vector2(icon, icon)), false, Color(1, 1, 1, p))

	# Hub in the middle names the weather under the mouse
	var hub := (INNER - 12.0) * _back(progress)
	draw_circle(center, hub, Color(BASE, 0.9 * progress), true, -1.0, true)
	draw_circle(center, hub, Color(1, 1, 1, 0.12 * progress), false, 1.5, true)
	var title: String = ITEMS[hovered][1] if hovered >= 0 else _name(current)
	draw_string(LIGHT, center + Vector2(-INNER, -12), tr("WEATHER"), HORIZONTAL_ALIGNMENT_CENTER, INNER * 2, 13, Color(1, 1, 1, 0.55 * progress))
	draw_string(BOLD, center + Vector2(-INNER, 18), tr(title), HORIZONTAL_ALIGNMENT_CENTER, INNER * 2, 28, Color(1, 1, 1, progress))


func _name(weather: String) -> String:
	for item in ITEMS:
		if item[0] == weather:
			return item[1]
	return ""


## Ring slice between radius r0 and r1, from angle a0 to a1, with a GAP-pixel gap on each side
func _sector(c: Vector2, r0: float, r1: float, a0: float, a1: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	var g1 := GAP / r1
	var g0 := GAP / r0
	for i in STEPS + 1:
		points.append(c + Vector2.from_angle(lerpf(a0 + g1, a1 - g1, float(i) / STEPS)) * r1)
	for i in STEPS + 1:
		points.append(c + Vector2.from_angle(lerpf(a1 - g0, a0 + g0, float(i) / STEPS)) * r0)
	return points


## Ease-out with a small overshoot, so the segments bounce into place
func _back(x: float) -> float:
	const C = 1.70158
	return 1.0 + (C + 1.0) * pow(x - 1.0, 3) + C * pow(x - 1.0, 2)
