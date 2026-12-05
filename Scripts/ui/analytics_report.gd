extends PanelContainer

## Popularity report for administrators (FR6.4): likes, time spent and sessions per destination,
## ranked by the backend's popularity score. Aggregated totals only, no per-user data.

signal closed

const Style = preload("res://Scripts/ui/menu_style.gd")
const BAR_WIDTH := 220.0

var grid := GridContainer.new()
var status := Style.label("", 18, false, 0.7)
var back: Button


func _ready() -> void:
	add_theme_stylebox_override("panel", Style.box(Style.PANEL, 18))
	set_anchors_and_offsets_preset(PRESET_CENTER)
	grow_horizontal = GROW_DIRECTION_BOTH
	grow_vertical = GROW_DIRECTION_BOTH
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 18)
	add_child(column)
	column.add_child(Style.label("Analytics report", 34, true))
	column.add_child(status)
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 28)
	grid.add_theme_constant_override("v_separation", 14)
	column.add_child(grid)
	back = Style.button("Back", close)
	back.custom_minimum_size.x = 160
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	column.add_child(back)
	Analytics.report_received.connect(_show)
	Analytics.report_failed.connect(func(code):
		status.text = tr("Administrators only") if code == "FORBIDDEN" else tr("Cannot reach server. Is the backend running?"))
	hide()


func open() -> void:
	show()
	status.text = tr("Loading...")
	for c in grid.get_children():
		c.queue_free()
	back.grab_focus()
	Analytics.fetch_report()


func close() -> void:
	if not visible:
		return
	hide()
	closed.emit()


func _show(rows: Array) -> void:
	status.text = tr("Most popular destinations, from likes and time spent")
	for c in grid.get_children():
		c.queue_free()
	for heading in ["Destination", "Likes", "Time spent", "Sessions", "Popularity"]:
		grid.add_child(Style.label(heading, 18, true, 0.7))
	for row in rows:
		grid.add_child(Style.label(_name(row.destinationId), 20, true))
		grid.add_child(Style.label(str(int(row.likes)), 20))
		grid.add_child(Style.label(_duration(int(row.totalTimeSeconds)), 20))
		grid.add_child(Style.label(str(int(row.sessions)), 20))
		grid.add_child(_bar(float(row.popularity)))


func _bar(value: float) -> Control:
	var track := Panel.new()
	track.custom_minimum_size = Vector2(BAR_WIDTH, 14)
	track.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	track.add_theme_stylebox_override("panel", Style.box(Color(1, 1, 1, 0.12), 7))
	var fill := Panel.new()
	fill.add_theme_stylebox_override("panel", Style.box(Style.ACCENT, 7))
	fill.size = Vector2(max(BAR_WIDTH * clamp(value, 0.0, 1.0), 14.0 if value > 0.0 else 0.0), 14)
	track.add_child(fill)
	return track


func _name(destination_id: String) -> String:
	for map in load("res://Scripts/main_menu.gd").MAPS:
		if map.id == destination_id:
			return tr(map.name)
	return destination_id


## 4 h 05 m, 12 m 30 s, 45 s
func _duration(seconds: int) -> String:
	if seconds >= 3600:
		return "%d h %02d m" % [seconds / 3600, seconds % 3600 / 60]
	if seconds >= 60:
		return "%d m %02d s" % [seconds / 60, seconds % 60]
	return "%d s" % seconds
