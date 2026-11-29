extends CharacterBody3D

class_name VRPlayer

## Takes over from the desktop player when an OpenXR runtime is running.
## Without one, it frees itself and the desktop game is untouched.

const MOVE_SPEED := 2.0
const SNAP_TURN_DEGREES := 30.0
const STICK_DEADZONE := 0.2
const MENU_DISTANCE := 0.8

@export var desktop_player: Node3D
## The desktop HUD. In VR it's moved into the menu panel's SubViewport.
@export var menu_ui: Control

@onready var camera: XRCamera3D = $XROrigin3D/XRCamera3D
@onready var left_hand: XRController3D = $XROrigin3D/LeftHand
@onready var right_hand: XRController3D = $XROrigin3D/RightHand
@onready var pointer: RayCast3D = $XROrigin3D/RightHand/Pointer
@onready var menu: Node3D = $XROrigin3D/Menu
@onready var menu_viewport: SubViewport = $XROrigin3D/Menu/SubViewport
@onready var menu_screen: MeshInstance3D = $XROrigin3D/Menu/Screen

var _xr: XRInterface
var _turn_ready := true
var _pointer_px := Vector2(-1, -1)


func _ready() -> void:
	_xr = XRServer.find_interface("OpenXR")
	if _xr == null or not _xr.is_initialized():
		queue_free()
		return

	set_physics_process(false)
	# shortcut: unshaded, but still tonemapped/exposed with the scene, so brightness shifts
	# with time of day. Upgrade to a separate overlay (OpenXRCompositionLayerQuad) if it's unreadable.
	menu_screen.get_surface_override_material(0).albedo_texture = menu_viewport.get_texture()
	left_hand.button_pressed.connect(_on_left_button_pressed)
	right_hand.button_pressed.connect(_on_right_button.bind(true))
	right_hand.button_released.connect(_on_right_button.bind(false))

	# The login modal is 2D and invisible in a headset: log in on the desktop window, and
	# drop back to it whenever the session ends (e.g. Log Out from the VR menu).
	AuthManager.login_succeeded.connect(_enter_vr.unbind(1))
	AuthManager.session_restored.connect(_enter_vr.unbind(1))
	AuthManager.logged_out.connect(_exit_vr)
	AuthManager.session_expired.connect(_exit_vr)
	if AuthManager.is_logged_in():
		_enter_vr.call_deferred()


func _enter_vr() -> void:
	if get_viewport().use_xr:
		return  # both auth signals can fire; only enter once

	if is_instance_valid(desktop_player):
		var start_yaw := get_viewport().get_camera_3d().global_rotation.y
		global_position = desktop_player.global_position
		rotation = Vector3(0, start_yaw, 0)
		desktop_player.queue_free()
	if menu_ui and menu_ui.get_parent() != menu_viewport:
		menu_ui.reparent(menu_viewport, false)
		menu_ui.visible = true  # the desktop H-to-hide state doesn't carry over

	var vp := get_viewport()
	vp.use_xr = true
	# FSR2 and the desktop resolution-target scale don't apply to headset rendering.
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = 1.0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)  # the XR runtime paces frames
	if _xr.display_refresh_rate > 0:
		Engine.physics_ticks_per_second = int(_xr.display_refresh_rate)

	camera.current = true
	set_physics_process(true)


func _exit_vr() -> void:
	_set_menu_open(false)
	get_viewport().use_xr = false
	set_physics_process(false)


func _physics_process(delta: float) -> void:
	_process_snap_turn()
	_process_pointer()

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
		_set_menu_open(not menu.visible)


func _set_menu_open(open: bool) -> void:
	menu.visible = open
	pointer.enabled = open
	menu_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if open else SubViewport.UPDATE_DISABLED
	_pointer_px = Vector2(-1, -1)
	if open:
		# Spawn facing the player, slightly below eye level.
		var forward := _head_forward()
		var origin := camera.global_position + forward * MENU_DISTANCE + Vector3.DOWN * 0.15
		menu.global_transform = Transform3D(Basis.looking_at(forward), origin)


## Turns the laser's hit on the panel into mouse motion inside the menu's SubViewport.
func _process_pointer() -> void:
	if not menu.visible or not pointer.is_colliding():
		return
	var local := menu.to_local(pointer.get_collision_point())
	var size: Vector2 = menu_screen.mesh.size
	var px := Vector2(local.x / size.x + 0.5, 0.5 - local.y / size.y) * Vector2(menu_viewport.size)
	if px == _pointer_px:
		return
	_pointer_px = px
	var ev := InputEventMouseMotion.new()
	ev.position = px
	ev.global_position = px
	menu_viewport.push_input(ev, true)


func _on_right_button(action: String, pressed: bool) -> void:
	if action != "trigger_click" or not menu.visible:
		return
	if pressed and not pointer.is_colliding():
		return  # still send releases off-panel, so a held click never sticks
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = pressed
	ev.position = _pointer_px
	ev.global_position = _pointer_px
	menu_viewport.push_input(ev, true)


## Arrow keys move the rig, for testing on a simulated runtime with no thumbsticks.
func _debug_keyboard_input() -> Vector2:
	return Vector2(
		float(Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_LEFT)),
		float(Input.is_physical_key_pressed(KEY_UP)) - float(Input.is_physical_key_pressed(KEY_DOWN)))
