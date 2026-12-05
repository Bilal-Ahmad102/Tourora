extends CharacterBody3D

@export var animation_tree: AnimationTree

const SPEED = 5.0
const JUMP_VELOCITY = 4.5
const TURN_SPEED = 10.0
## Fly mode speed in m/s, and how much faster it goes with run held
const FLY_SPEED = 15.0
const FLY_BOOST = 6.0

@onready var model: Node3D = $Xbot
@onready var camera: Camera3D = $Cam_pivot/SpringArm3D/Camera3D
@onready var state_machine: LimboHSM = $StateMachine
@onready var collision: CollisionShape3D = $CollisionShape3D

## Flying passes through everything, toward wherever the camera looks
var flying := false
## Fly speed in m/s before the run boost. The mouse wheel changes it while flying.
var fly_speed := FLY_SPEED
## Half width of the walkable square on terrain maps (their walls), which flying also keeps to;
## 0 on maps without one
var fly_limit := 0.0


func _ready() -> void:
	# The Running clip holds its first pose for one frame (its last frame already matches
	# frame 0), so the run froze for a moment every loop. Cut that extra frame.
	drop_first_frame($Xbot/AnimationPlayer.get_animation("Running"))
	add_child(preload("res://Scripts/ui/map_hud.gd").new())


## Removes the first 1/30 s of an animation and shifts the rest back.
## Does nothing if the first frame is already gone, so it's safe when the clip is shared.
func drop_first_frame(anim: Animation) -> void:
	const FRAME = 1.0 / 30.0
	var root_track = anim.find_track(NodePath("Armature/Skeleton3D:root"), Animation.TYPE_POSITION_3D)
	if not anim.position_track_interpolate(root_track, FRAME).is_equal_approx(anim.position_track_interpolate(root_track, 0.0)):
		return
	for t in anim.get_track_count():
		var keys = [[0.0, _sample(anim, t, FRAME)]]
		for k in anim.track_get_key_count(t):
			var time = anim.track_get_key_time(t, k)
			if time > FRAME + 0.001:
				keys.append([time - FRAME, anim.track_get_key_value(t, k)])
		while anim.track_get_key_count(t) > 0:
			anim.track_remove_key(t, 0)
		for key in keys:
			anim.track_insert_key(t, key[0], key[1])
	anim.length -= FRAME


func _sample(anim: Animation, track: int, time: float):
	match anim.track_get_type(track):
		Animation.TYPE_POSITION_3D:
			return anim.position_track_interpolate(track, time)
		Animation.TYPE_ROTATION_3D:
			return anim.rotation_track_interpolate(track, time)
		Animation.TYPE_SCALE_3D:
			return anim.scale_track_interpolate(track, time)
	return anim.value_track_interpolate(track, time)


func _unhandled_input(event: InputEvent) -> void:
	if flying and event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			fly_speed = minf(fly_speed * 1.25, 200.0)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			fly_speed = maxf(fly_speed / 1.25, 1.0)


func _physics_process(delta):
	if Input.is_action_just_pressed("fly"):
		set_flying(not flying)
	if flying:
		handle_flying(delta)
	else:
		handle_movements(delta)


## Fly mode turns off collision and gravity. Leaving it drops the player onto the ground below,
## and does nothing where there's no ground to land on.
func set_flying(enabled: bool) -> void:
	if not enabled:
		var hit := get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(global_position + Vector3.UP, global_position + Vector3.DOWN * 5000.0, collision_mask, [get_rid()]))
		if hit.is_empty():
			return
		global_position = hit.position + Vector3.UP * 0.1
	flying = enabled
	collision.disabled = enabled
	velocity = Vector3.ZERO
	# Past the walls there's no map, no ground collision and no detailed terrain to fly over
	var terrain := get_tree().current_scene.get_node_or_null("Terrain")
	fly_limit = terrain.walk_limit if terrain and "walk_limit" in terrain else 0.0


func handle_flying(delta: float) -> void:
	state_machine.dispatch(&"to_idle")
	var input_vector = Input.get_vector("move_left", "move_right", "move_backward", "move_forward")
	var direction = -camera.global_basis.z * input_vector.y + camera.global_basis.x * input_vector.x
	direction.y += Input.get_action_strength("fly_up") - Input.get_action_strength("fly_down")
	var speed = fly_speed * (FLY_BOOST if Input.is_action_pressed("run") else 1.0)
	# Ease in and out so starts and stops aren't jerky
	velocity = velocity.lerp(direction.limit_length(1.0) * speed, minf(1.0, 6.0 * delta))
	var flat = Vector3(direction.x, 0.0, direction.z)
	if flat.length() > 0.1:
		model.global_rotation.y = lerp_angle(model.global_rotation.y, atan2(flat.x, flat.z), TURN_SPEED * delta)
	global_position += velocity * delta
	if fly_limit > 0.0:
		global_position.x = clampf(global_position.x, -fly_limit, fly_limit)
		global_position.z = clampf(global_position.z, -fly_limit, fly_limit)


func handle_movements(delta:float) -> void:

	var input_vector = Input.get_vector("move_left","move_right","move_backward","move_forward")

	# Move direction on the ground plane, relative to where the camera looks
	var cam_forward = -camera.global_basis.z
	cam_forward.y = 0.0
	cam_forward = cam_forward.normalized()
	var cam_right = camera.global_basis.x
	cam_right.y = 0.0
	cam_right = cam_right.normalized()
	var direction = cam_forward * input_vector.y + cam_right * input_vector.x

	# Turn only the model, so the camera pivot doesn't spin with the body. The direction is in world
	# space, so set the model's world yaw: the player itself may be placed rotated in a level.
	if direction.length() > 0.0:
		model.global_rotation.y = lerp_angle(model.global_rotation.y, atan2(direction.x, direction.z), TURN_SPEED * delta)
		state_machine.dispatch(&"to_run" if Input.is_action_pressed("run") else &"to_walk")
	else:
		state_machine.dispatch(&"to_idle")

	# Root motion is the animation's position change this frame, in the model's local space
	var root_motion = animation_tree.get_root_motion_position()
	var horizontal = (model.global_basis * root_motion) / delta
	velocity.x = horizontal.x
	velocity.z = horizontal.z

	if not is_on_floor():
		velocity.y += get_gravity().y * delta
	else:
		velocity.y = 0.0

	move_and_slide()
