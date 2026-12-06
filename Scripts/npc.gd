extends AnimatableBody3D

## A person in the world who stands, sits, or walks a route back and forth, with the model's own
## Idle, Sitting and Walk animations. Kept on the ground below it, so terrain height doesn't matter.
## Also drives a vehicle: give it a vehicle model, mode "walk" and loop on, with a seated NPC child.

@export var model: PackedScene
@export_enum("idle", "sit", "walk") var mode := "idle"
## Points to walk to, as offsets from where the NPC is placed. Walked to the end and back,
## or round in a circle when loop is on.
@export var route: PackedVector3Array
@export var loop := false
## Metres per second
@export var speed := 1.1
## Seconds to stand at each end of the route
@export var pause := 3.0
## Material name -> colour, to dress the model for its place (e.g. "Skin", "Shirt", "Pants")
@export var colors: Dictionary
## Off for a driver, who moves with the vehicle instead
@export var on_ground := true
## Off for a driver, so the vehicle's collision is the only one
@export var solid := true
## Metres tall the model is scaled to, as the source models come at different scales. 0 keeps the
## model's own size (vehicles).
@export var height := 1.75
## Turns per second towards the walking direction
const TURN = 6.0

var body: Node3D
var anim: AnimationPlayer
var points: Array[Vector3] = []
var target := 1
var step := 1
var wait := 0.0


func _ready() -> void:
	body = model.instantiate()
	add_child(body)
	if height > 0.0:
		var size := _bounds(body).size.y
		if size > 0.0:
			body.scale = Vector3.ONE * height / size
	# Stand it on its lowest point, for models whose origin is in the middle
	body.position.y -= _bounds(body).position.y
	_dress(body)
	anim = body.find_child("AnimationPlayer", true, false)
	if solid and not get_children().any(func(c): return c is CollisionShape3D):
		var shape := CapsuleShape3D.new()
		shape.radius = 0.3
		shape.height = 1.7
		var collision := CollisionShape3D.new()
		collision.shape = shape
		collision.position.y = 0.85
		add_child(collision)
	if not solid:
		collision_layer = 0
		# Rides along with its parent; synced to physics it would lag behind a moving vehicle
		sync_to_physics = false
	points.append(global_position)
	for offset in route:
		points.append(global_position + global_basis * offset)
	if on_ground:
		global_position = _grounded(global_position)
	_play("Sitting" if mode == "sit" else "Walk" if mode == "walk" and points.size() > 1 else "Idle")


func _physics_process(delta: float) -> void:
	if mode != "walk" or points.size() < 2:
		return
	if wait > 0.0:
		wait -= delta
		if wait <= 0.0:
			_play("Walk")
		return
	var to := points[target] - global_position
	to.y = 0.0
	var move := speed * delta
	var pos := global_position
	if to.length() <= move:
		pos = Vector3(points[target].x, pos.y, points[target].z)
		_next_target()
	else:
		pos += to.normalized() * move
		# Models face +Z
		rotation.y = lerp_angle(rotation.y, atan2(to.x, to.z), minf(1.0, TURN * delta))
	global_position = _grounded(pos) if on_ground else pos


func _next_target() -> void:
	if loop:
		target = (target + 1) % points.size()
		return
	if target + step < 0 or target + step >= points.size():
		step = -step
		wait = pause
		if pause > 0.0:
			_play("Idle")
	target += step


## The ground straight below p, or p itself where there is none
func _grounded(p: Vector3) -> Vector3:
	var query := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 2.0, p + Vector3.DOWN * 6.0)
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return hit.position if hit else p


## Plays the model's animation ending in word ("Idle", "Walk", "Sitting"), looped, from a random
## point so a crowd doesn't move in step
func _play(word: String) -> void:
	if not anim:
		return
	for name in anim.get_animation_list():
		var short := String(name).get_slice("|", 1) if "|" in name else String(name)
		if short == word or short.ends_with("_" + word):
			anim.get_animation(name).loop_mode = Animation.LOOP_LINEAR
			anim.play(name)
			anim.seek(randf() * anim.current_animation_length)
			return


## Bounds of the model's meshes in its rest pose, in this node's space
func _bounds(node: Node, acc := AABB()) -> AABB:
	if node is MeshInstance3D:
		var box: AABB = (global_transform.affine_inverse() * node.global_transform) * node.get_aabb()
		acc = box if acc.size == Vector3.ZERO else acc.merge(box)
	for child in node.get_children():
		acc = _bounds(child, acc)
	return acc


func _dress(node: Node) -> void:
	if node is MeshInstance3D:
		for i in node.mesh.get_surface_count():
			var mat := node.mesh.surface_get_material(i) as BaseMaterial3D
			if mat and colors.has(mat.resource_name):
				var dressed := mat.duplicate() as BaseMaterial3D
				dressed.albedo_color = colors[mat.resource_name]
				node.set_surface_override_material(i, dressed)
	for child in node.get_children():
		_dress(child)
