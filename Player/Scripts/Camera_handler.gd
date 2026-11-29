extends Node3D


@onready var spring_arm_3d: SpringArm3D = $SpringArm3D
@onready var body_meshes = get_parent().get_node("Xbot").find_children("*", "MeshInstance3D")
@onready var third_person_length = spring_arm_3d.spring_length

## Seconds the camera takes to move between views
const SWITCH_TIME = 0.3
## Radians per second the camera turns with the right stick fully pushed
const STICK_LOOK_SPEED = 3.0

var first_person = false
var switch_tween: Tween

func _ready() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


# Capture/un-capture the cursor (show or hide cursor)
func _physics_process(delta):
	if Input.is_action_just_pressed("toggle_cursor"):
		if Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		else:
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	if Input.is_action_just_pressed("toggle_view"):
		set_first_person(not first_person)
	# Right stick look. While the weather wheel is held the stick picks a weather instead.
	if not Input.is_action_pressed("weather_wheel"):
		var look = Input.get_vector("look_left", "look_right", "look_up", "look_down")
		rotate_y(-look.x * STICK_LOOK_SPEED * Settings.look_sensitivity * delta)
		spring_arm_3d.rotate_x(look.y * STICK_LOOK_SPEED * Settings.look_sensitivity * delta)


# First person pulls the camera into the pivot (head height) and hides the body,
# leaving only its shadow. The body hides once the camera arrives, and shows as soon as it leaves.
func set_first_person(enabled: bool) -> void:
	first_person = enabled
	if switch_tween:
		switch_tween.kill()
	if not enabled:
		set_body_visible(true)
	switch_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	switch_tween.tween_property(spring_arm_3d, "spring_length", 0.0 if enabled else third_person_length, SWITCH_TIME)
	if enabled:
		switch_tween.tween_callback(set_body_visible.bind(false))


func set_body_visible(body_visible: bool) -> void:
	for mesh in body_meshes:
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if body_visible else GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY

# If cursor is captured (hidden), rotate the root node along y-axis
# and the arm around x-axis
func _input(event):
	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		var mouse_delta = event.relative * Settings.look_sensitivity
		rotate_y(deg_to_rad(-mouse_delta.x * 0.1))
		spring_arm_3d.rotate_x(deg_to_rad(mouse_delta.y * 0.1))
