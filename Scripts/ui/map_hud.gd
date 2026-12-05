extends CanvasLayer

## Minimap in the top-left corner, a full map on the map action (M, or Share on a controller),
## and the fly speed under the minimap while flying. Added by the player, so every level has it.
## The map is one picture of the level taken from straight above when it loads. It's drawn
## unlit, so it reads the same by day and by night.

const Style = preload("res://Scripts/ui/menu_style.gd")
## Size of the minimap on screen, and the most meters across it shows
const MINI_SIZE = 200.0
const MINI_METERS = 200.0
## Longest side of the map picture, in pixels
const MAP_PIXELS = 2048

var player: Node3D
var map_texture: Texture2D
## Ground the picture covers: X and Z in meters, north (-Z) at the top
var area: Rect2
var mini := Control.new()
var full := Control.new()
var speed_panel := PanelContainer.new()
var speed_label := Style.label("", 18, true)


func _ready() -> void:
	player = get_parent()
	layer = 5
	mini.position = Vector2(16, 16)
	mini.size = Vector2(MINI_SIZE, MINI_SIZE)
	mini.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mini.draw.connect(_draw_mini)
	mini.hide()
	add_child(mini)
	speed_panel.add_theme_stylebox_override("panel", Style.box(Style.PANEL, 10))
	speed_panel.position = Vector2(16, 24 + MINI_SIZE)
	speed_panel.add_child(speed_label)
	speed_panel.hide()
	add_child(speed_panel)
	full.set_anchors_preset(Control.PRESET_FULL_RECT)
	full.mouse_filter = Control.MOUSE_FILTER_IGNORE
	full.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	full.draw.connect(_draw_full)
	full.hide()
	add_child(full)
	_capture()


func _process(_delta: float) -> void:
	mini.queue_redraw()
	if full.visible:
		full.queue_redraw()
	speed_panel.visible = player.flying and not full.visible
	if player.flying:
		var boost: float = player.FLY_BOOST if Input.is_action_pressed("run") else 1.0
		speed_label.text = tr("Flying  %d m/s") % roundi(player.fly_speed * boost)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("map") and map_texture:
		full.visible = not full.visible
		mini.visible = not full.visible
		get_viewport().set_input_as_handled()


## Renders the level once from above with an orthographic camera into a picture
func _capture() -> void:
	# Let the terrain, props and rocks build first
	await get_tree().create_timer(1.0).timeout
	var scene := get_tree().current_scene
	# Grass fields that follow the player would paint the whole map with blades seen from above
	var hidden := get_tree().get_nodes_in_group("hide_from_minimap")
	for n in hidden:
		n.hide()
	var box := _bounds(scene)
	var terrain := scene.get_node_or_null("Terrain")
	if terrain and "walk_limit" in terrain:
		# Terrain levels reach the horizon; map only the part the player can walk on
		area = Rect2(-terrain.walk_limit, -terrain.walk_limit, terrain.walk_limit * 2.0, terrain.walk_limit * 2.0)
	else:
		area = Rect2(box.position.x, box.position.z, box.size.x, box.size.z)
		area = area.grow(maxf(area.size.x, area.size.y) * 0.1)
	var view := SubViewport.new()
	var aspect := area.size.x / area.size.y
	view.size = Vector2i(MAP_PIXELS, roundi(MAP_PIXELS / aspect)) if aspect >= 1.0 else Vector2i(roundi(MAP_PIXELS * aspect), MAP_PIXELS)
	view.debug_draw = Viewport.DEBUG_DRAW_UNSHADED
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.size = area.size.y
	cam.position = Vector3(area.get_center().x, box.end.y + 50.0, area.get_center().y)
	cam.rotation.x = -PI * 0.5
	cam.far = box.size.y + 200.0
	# Plain background instead of the sky, and no fog
	cam.environment = Environment.new()
	cam.environment.background_mode = Environment.BG_COLOR
	cam.environment.background_color = Color(0.1, 0.12, 0.15)
	view.add_child(cam)
	add_child(view)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	for n in hidden:
		n.show()
	var image := view.get_texture().get_image()
	image.generate_mipmaps()
	map_texture = ImageTexture.create_from_image(image)
	view.queue_free()
	mini.visible = not full.visible


## Box around everything drawn in the level, leaving out the big pieces like the far terrain
## and the sea that follows the camera
func _bounds(scene: Node) -> AABB:
	var box := AABB()
	var first := true
	for n in scene.find_children("*", "GeometryInstance3D", true, false):
		if n is GPUParticles3D or n is CPUParticles3D or not n.is_visible_in_tree():
			continue
		var b: AABB = n.global_transform * n.get_aabb()
		if b.size.x > 400.0 or b.size.z > 400.0:
			continue
		box = b if first else box.merge(b)
		first = false
	return box


func _draw_mini() -> void:
	mini.draw_style_box(Style.box(Style.PANEL, 12), Rect2(Vector2.ZERO, mini.size))
	var inner := Rect2(Vector2(6, 6), mini.size - Vector2(12, 12))
	var meters := minf(MINI_METERS, maxf(area.size.x, area.size.y) * 0.4)
	var here := Vector2(player.global_position.x, player.global_position.z)
	var view := Rect2(here - Vector2(meters, meters) * 0.5, Vector2(meters, meters))
	# Near the edge of the level only part of the view has map under it
	var shown := view.intersection(area)
	if shown.has_area():
		var to_screen := inner.size / view.size
		var to_texture := Vector2(map_texture.get_size()) / area.size
		mini.draw_texture_rect_region(map_texture,
			Rect2(inner.position + (shown.position - view.position) * to_screen, shown.size * to_screen),
			Rect2((shown.position - area.position) * to_texture, shown.size * to_texture))
	_draw_arrow(mini, inner.get_center(), 8.0)
	mini.draw_string(Style.BOLD, Vector2(inner.position.x, inner.position.y + 18), tr("N"), HORIZONTAL_ALIGNMENT_CENTER, inner.size.x, 16, Style.ACCENT)


func _draw_full() -> void:
	full.draw_rect(Rect2(Vector2.ZERO, full.size), Color(0, 0, 0, 0.6))
	var room := Rect2(Vector2(40, 80), full.size - Vector2(80, 120))
	var scale := minf(room.size.x / area.size.x, room.size.y / area.size.y)
	var dest := Rect2(room.get_center() - area.size * scale * 0.5, area.size * scale)
	full.draw_style_box(Style.box(Style.PANEL, 14), dest.grow(8))
	full.draw_texture_rect(map_texture, dest, false)
	var here := Vector2(player.global_position.x, player.global_position.z)
	_draw_arrow(full, dest.position + (here - area.position) * scale, 11.0)
	full.draw_string(Style.BOLD, Vector2(0, 52), tr("Map"), HORIZONTAL_ALIGNMENT_CENTER, full.size.x, 30)
	full.draw_string(Style.LIGHT, Vector2(0, full.size.y - 14), tr("N is up   ·   M to close"), HORIZONTAL_ALIGNMENT_CENTER, full.size.x, 16, Color(1, 1, 1, 0.8))


## Gold arrow at the player, pointing where the camera looks
func _draw_arrow(canvas: Control, at: Vector2, s: float) -> void:
	var cam := get_tree().root.get_camera_3d()  # in VR this HUD sits in the panel's SubViewport
	var basis: Basis = cam.global_basis if cam else player.global_basis
	var dir := Vector2(-basis.z.x, -basis.z.z)
	if dir.length() < 0.1:
		# Looking straight down, the top of the screen is the way ahead
		dir = Vector2(basis.y.x, basis.y.z)
	dir = dir.normalized()
	var side := Vector2(-dir.y, dir.x)
	var points := PackedVector2Array([at + dir * s * 1.4, at - dir * s * 0.8 + side * s, at - dir * s * 0.35, at - dir * s * 0.8 - side * s])
	canvas.draw_colored_polygon(points, Style.ACCENT)
	points.append(points[0])
	canvas.draw_polyline(points, Color(0, 0, 0, 0.7), 1.5, true)
