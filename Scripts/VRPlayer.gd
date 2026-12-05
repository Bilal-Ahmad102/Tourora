extends CharacterBody3D

class_name VRPlayer

## Autoload (VR). When an OpenXR runtime is running, the game shows in the headset from launch.
## Every menu and HUD of the current scene moves onto a floating panel you click with the
## right-hand laser and trigger. In a level the rig also takes over from the desktop player.
## Without a runtime it frees itself and the desktop game is untouched.

const MOVE_SPEED := 2.0
const SNAP_TURN_DEGREES := 30.0
const STICK_DEADZONE := 0.2
const MENU_DISTANCE := 1.0
## Panel width in meters, and the 2D size the menus are laid out at
const PANEL_WIDTH := 1.2
const PANEL_PIXELS := Vector2i(1280, 720)
## The HUD in levels (time dial, weather wheel, minimap): a see-through layer this far in front
## of the eyes and this wide, laid out like the desktop screen
const HUD_DISTANCE := 1.5
const HUD_WIDTH := 1.6
## The HUD stays put while you look around it, and glides back in front once you turn further
## than this away from it
const HUD_FOLLOW_DEGREES := 45.0

## Read by the map HUD, which was written for the desktop player
var flying := false
var fly_speed := 0.0

@onready var camera: XRCamera3D = $XROrigin3D/XRCamera3D
@onready var left_hand: XRController3D = $XROrigin3D/LeftHand
@onready var right_hand: XRController3D = $XROrigin3D/RightHand
@onready var laser: Node3D = $XROrigin3D/RightHand/Pointer
@onready var menu: Node3D = $XROrigin3D/Menu
@onready var menu_viewport: SubViewport = $XROrigin3D/Menu/SubViewport
@onready var menu_screen: MeshInstance3D = $XROrigin3D/Menu/Screen

var _xr: XRInterface
var _turn_ready := true
var _pointer_px := Vector2(-1, -1)
var _panel_size := Vector2.ZERO
var _scene: Node
## True in a level (the scene has a desktop Player), false in the login screen and menus
var _in_level := false
## UI nodes moved onto the panel from the current scene; freed when the scene changes
var _adopted: Array[Node] = []
var _pause_menu: Node
var _hud: MeshInstance3D
var _hud_viewport: SubViewport
var _hud_size := Vector2.ZERO
## The SubViewport the laser last pointed into, so a release lands where the press did
var _pointer_vp: SubViewport
var _trigger_down := false
var _hud_following := false


func _ready() -> void:
	_xr = XRServer.find_interface("OpenXR")
	if _xr == null or not _xr.is_initialized():
		queue_free()
		return

	process_mode = Node.PROCESS_MODE_ALWAYS  # menus pause the tree, and the laser must still click
	menu_viewport.size = PANEL_PIXELS
	_panel_size = Vector2(PANEL_WIDTH, PANEL_WIDTH * PANEL_PIXELS.y / PANEL_PIXELS.x)
	menu_screen.mesh.size = _panel_size
	# shortcut: unshaded, but still tonemapped/exposed with the scene, so brightness shifts
	# with time of day. Upgrade to a separate overlay (OpenXRCompositionLayerQuad) if it's unreadable.
	menu_screen.get_surface_override_material(0).albedo_texture = menu_viewport.get_texture()
	_build_hud()
	left_hand.button_pressed.connect(_on_left_button_pressed)
	right_hand.button_pressed.connect(_on_right_button.bind(true))
	right_hand.button_released.connect(_on_right_button.bind(false))
	get_tree().node_added.connect(_on_node_added)

	var vp := get_viewport()
	# Desktop FSR breaks headset rendering. Resolution is lowered by the OpenXR render target
	# multiplier in project settings instead.
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = 1.0
	vp.use_xr = true
	# A headset draws two large views every frame, so start from the Low preset (no MSAA,
	# hard shadows, half grass). Not saved unless the player saves settings in VR.
	Settings.quality = "low"
	Settings.grass_amount = minf(Settings.grass_amount, 0.5)
	Settings.apply()
	vp.use_taa = false  # smears with head motion in VR and costs a full pass
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)  # the XR runtime paces frames
	# 72 Hz is the lowest rate Quest headsets run at: the easiest frame budget to hold.
	if 72.0 in _xr.get_available_display_refresh_rates():
		_xr.display_refresh_rate = 72.0
	if _xr.display_refresh_rate > 0:
		Engine.physics_ticks_per_second = int(_xr.display_refresh_rate)
	camera.current = true


func _process(delta: float) -> void:
	var scene := get_tree().current_scene
	if scene and scene != _scene:
		_scene = scene
		_on_scene_changed()
	_follow_hud(delta)
	_process_pointer()
	if _in_level and menu.visible and is_instance_valid(_pause_menu) and not get_tree().paused:
		_set_menu_open(false)  # Resume unpaused the game


func _on_scene_changed() -> void:
	for n in _adopted:
		if is_instance_valid(n):
			# The old scene's UI outlived its scene. Take it out of the tree now, so it can't
			# process this frame against nodes that scene already freed (e.g. the time dial's sky).
			n.get_parent().remove_child(n)
			n.queue_free()
	_adopted.clear()
	_pause_menu = null
	var desktop := _scene.get_node_or_null("Player") as Node3D
	_in_level = desktop != null
	for n in _scene.find_children("*", "", true, false):
		if _is_ui_root(n):
			_adopt(n)

	velocity = Vector3.ZERO
	if _in_level:
		_take_over(desktop)
		_cut_screen_space_effects()
	else:
		global_transform = Transform3D.IDENTITY
	camera.current = true
	_set_menu_open(not _in_level)


## A menu or HUD root: a CanvasLayer, or a Control that isn't inside another 2D node. A Control
## scene root itself stays put (moving the current scene breaks scene changes), so its children go.
func _is_ui_root(n: Node) -> bool:
	if n == _scene or _on_panel(n):
		return false
	var parent := n.get_parent()
	for p in _ancestors(n):
		if p is CanvasLayer:
			return false
	if n is CanvasLayer:
		return true
	return n is Control and (not parent is CanvasItem or parent == _scene)


func _ancestors(n: Node) -> Array[Node]:
	var out: Array[Node] = []
	var p := n.get_parent()
	while p and p != _scene:
		out.append(p)
		p = p.get_parent()
	return out


func _on_panel(n: Node) -> bool:
	return menu_viewport.is_ancestor_of(n) or _hud_viewport.is_ancestor_of(n)


## Menus go on the menu panel. In a level only the pause menu does; the rest is HUD.
func _adopt(n: Node) -> void:
	if not is_instance_valid(n) or not n.is_inside_tree() or _on_panel(n):
		return
	var to_menu := not _in_level or (n.has_method("open") and n.has_method("close"))
	if _in_level and to_menu:
		_pause_menu = n
	n.reparent(menu_viewport if to_menu else _hud_viewport, false)
	_adopted.append(n)


## UI made after the scene loaded (e.g. the map HUD) goes onto the panel too.
func _on_node_added(n: Node) -> void:
	if is_instance_valid(_scene) and _scene.is_ancestor_of(n) and _is_ui_root(n):
		_adopt.call_deferred(n)


func _take_over(desktop: Node3D) -> void:
	var desktop_cam := get_viewport().get_camera_3d()
	var yaw := desktop_cam.global_rotation.y if desktop_cam and desktop_cam != camera else desktop.global_rotation.y
	global_position = desktop.global_position
	rotation = Vector3(0, yaw, 0)
	# Nodes that follow the desktop player (snow footprints, the map HUD) follow the rig instead.
	for n in _scene.find_children("*", "", true, false) + _hud_viewport.find_children("*", "", true, false):
		if n.get("player") == desktop:
			n.set("player", self)
	desktop.queue_free()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE  # the panel takes pushed mouse events


## SDFGI, SSR, SSAO and SSIL are among the most expensive passes, and are drawn per eye in VR.
func _cut_screen_space_effects() -> void:
	for n in _scene.find_children("*", "WorldEnvironment", true, false):
		var env: Environment = n.environment
		if env:
			env.sdfgi_enabled = false
			env.ssr_enabled = false
			env.ssao_enabled = false
			env.ssil_enabled = false


func _physics_process(delta: float) -> void:
	if not _in_level or get_tree().paused:
		return  # no walking in menus or behind the pause menu
	_process_snap_turn()

	var input := left_hand.get_vector2("primary")
	if input.length() < STICK_DEADZONE:
		input = _debug_keyboard_input()

	# Move relative to where the head faces, flattened onto the ground.
	var forward := _head_forward()
	var right := forward.cross(Vector3.UP)
	var move := (right * input.x + forward * input.y) * MOVE_SPEED

	velocity.x = move.x
	velocity.z = move.z
	if not is_on_floor():
		velocity += get_gravity() * delta
	# shortcut: the capsule stays at the rig origin, so walking around a real room lets the
	# head pass through walls. Upgrade by recentering the body under the camera each frame.
	move_and_slide()


func _head_forward() -> Vector3:
	var forward := -camera.global_basis.z
	forward.y = 0
	return forward.normalized()


func _process_snap_turn() -> void:
	var x := right_hand.get_vector2("primary").x
	if absf(x) < STICK_DEADZONE * 2:
		_turn_ready = true
		return
	if not _turn_ready:
		return
	_turn_ready = false

	# Rotate around the head, not the rig origin, so the view doesn't swing sideways.
	var pivot := camera.global_position
	var t := global_transform
	t.origin -= pivot
	t = t.rotated(Vector3.UP, deg_to_rad(-SNAP_TURN_DEGREES * signf(x)))
	t.origin += pivot
	global_transform = t


func _on_left_button_pressed(action: String) -> void:
	if action == "menu_button" or action == "by_button":
		# In a level it toggles the pause menu; in menus the panel stays up and comes back in front.
		_set_menu_open(not menu.visible or not _in_level)
	elif action == "ax_button":  # X: full map, like M on the desktop
		_push_action("map", true)
		_push_action("map", false)


## Sends a desktop input action to the HUD, which only hears the SubViewport it sits in.
func _push_action(action: String, pressed: bool) -> void:
	if not _in_level or menu.visible:
		return
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = pressed
	_hud_viewport.push_input(ev)


func _set_menu_open(open: bool) -> void:
	menu.visible = open
	_hud.visible = _in_level and not open
	# A SubViewport outside a container only redraws when told to
	_hud_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if _hud.visible else SubViewport.UPDATE_DISABLED
	if _hud.visible:
		_hud.global_transform = _hud_target()
	laser.visible = open or _in_level
	menu_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if open else SubViewport.UPDATE_DISABLED
	_pointer_px = Vector2(-1, -1)
	# The pause menu pauses the game while it's up. Only call it when that state changes.
	if _in_level and is_instance_valid(_pause_menu) and open != get_tree().paused:
		_pause_menu.call("open" if open else "close")
	if open:
		# Spawn facing the player, slightly below eye level.
		var forward := _head_forward()
		var origin := camera.global_position + forward * MENU_DISTANCE + Vector3.DOWN * 0.15
		menu.global_transform = Transform3D(Basis.looking_at(forward), origin)


## The panel the laser can click right now: [quad, size in meters, SubViewport], or [].
func _pointer_target() -> Array:
	if menu.visible:
		return [menu, _panel_size, menu_viewport]
	if _hud.visible:
		return [_hud, _hud_size, _hud_viewport]
	return []


## Where the right-hand laser meets a panel, in its pixels, or (-1, -1) off it.
## Plain ray/plane math, so it still works while the tree (and physics) is paused.
func _laser_px(panel: Node3D, size: Vector2) -> Vector2:
	var n := panel.global_basis.z
	var from := right_hand.global_position
	var dir := -right_hand.global_basis.z
	var denom := dir.dot(n)
	if absf(denom) < 0.0001:
		return Vector2(-1, -1)
	var t := (panel.global_position - from).dot(n) / denom
	if t <= 0.0:
		return Vector2(-1, -1)
	var local := panel.to_local(from + dir * t)
	if absf(local.x) > size.x * 0.5 or absf(local.y) > size.y * 0.5:
		return Vector2(-1, -1)
	return Vector2(local.x / size.x + 0.5, 0.5 - local.y / size.y) * Vector2(PANEL_PIXELS)


## Turns the laser's hit on a panel into mouse motion inside that panel's SubViewport.
func _process_pointer() -> void:
	var target := _pointer_target()
	if target.is_empty():
		return
	var px := _laser_px(target[0], target[1])
	if px.x < 0.0 or (px == _pointer_px and target[2] == _pointer_vp):
		return
	_pointer_px = px
	_pointer_vp = target[2]
	var ev := InputEventMouseMotion.new()
	ev.position = px
	ev.global_position = px
	_pointer_vp.push_input(ev, true)


func _on_right_button(action: String, pressed: bool) -> void:
	if action == "ax_button":  # A: hold for the weather wheel, point, release to pick
		_push_action("weather_wheel", pressed)
		return
	# Hold B for time forward, the right grip for time back, like the D-pad on a gamepad
	if action == "by_button" or action == "grip_click":
		var time_action := "time_forward" if action == "by_button" else "time_back"
		if pressed and _in_level and not menu.visible:
			Input.action_press(time_action)
		else:
			Input.action_release(time_action)
		return
	if action != "trigger_click":
		return
	if pressed:
		var target := _pointer_target()
		if target.is_empty() or _laser_px(target[0], target[1]).x < 0.0:
			return
		_pointer_vp = target[2]
	elif _pointer_vp == null:
		return  # releases still go to where the press went, so a held click never sticks
	_trigger_down = pressed
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = pressed
	ev.position = _pointer_px
	ev.global_position = _pointer_px
	_pointer_vp.push_input(ev, true)


func _build_hud() -> void:
	_hud_viewport = SubViewport.new()
	_hud_viewport.name = "Hud"
	_hud_viewport.size = PANEL_PIXELS
	_hud_viewport.transparent_bg = true
	_hud_viewport.disable_3d = true
	_hud_viewport.gui_embed_subwindows = true
	_hud_size = Vector2(HUD_WIDTH, HUD_WIDTH * PANEL_PIXELS.y / PANEL_PIXELS.x)
	var quad := QuadMesh.new()
	quad.size = _hud_size
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.no_depth_test = true  # always on top of the world, like the desktop HUD
	mat.albedo_texture = _hud_viewport.get_texture()
	_hud = MeshInstance3D.new()
	_hud.mesh = quad
	_hud.material_override = mat
	_hud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hud.visible = false
	_hud.add_child(_hud_viewport)
	# In the rig, not on the camera: a head-locked HUD moves away whenever you turn to look at it.
	$XROrigin3D.add_child(_hud)


## Straight ahead of the head at eye height, facing it.
func _hud_target() -> Transform3D:
	var forward := _head_forward()
	return Transform3D(Basis.looking_at(forward), camera.global_position + forward * HUD_DISTANCE)


func _follow_hud(delta: float) -> void:
	if not _hud.visible or (_trigger_down and _pointer_vp == _hud_viewport):
		return  # never pull the dial away mid-drag
	var to_hud := _hud.global_position - camera.global_position
	to_hud.y = 0.0
	var away := rad_to_deg(to_hud.angle_to(_head_forward()))
	if away > HUD_FOLLOW_DEGREES:
		_hud_following = true
	elif away < 3.0:
		_hud_following = false
	var target := _hud_target()
	if not _hud_following:
		target.basis = _hud.global_basis
		target.origin = Vector3(_hud.global_position.x, target.origin.y, _hud.global_position.z)
	_hud.global_transform = _hud.global_transform.interpolate_with(target, minf(1.0, delta * 4.0))


## Arrow keys move the rig, for testing on a simulated runtime with no thumbsticks.
func _debug_keyboard_input() -> Vector2:
	return Vector2(
		float(Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_LEFT)),
		float(Input.is_physical_key_pressed(KEY_UP)) - float(Input.is_physical_key_pressed(KEY_DOWN)))

