extends CharacterBody3D

@export var animation_tree: AnimationTree

const SPEED = 5.0
const JUMP_VELOCITY = 4.5
const TURN_SPEED = 10.0

@onready var model: Node3D = $Xbot
@onready var camera: Camera3D = $Cam_pivot/SpringArm3D/Camera3D
@onready var state_machine: LimboHSM = $StateMachine


func _physics_process(delta):

	handle_movements(delta)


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

	# Turn only the model, so the camera pivot doesn't spin with the body
	if direction.length() > 0.0:
		model.rotation.y = lerp_angle(model.rotation.y, atan2(direction.x, direction.z), TURN_SPEED * delta)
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
