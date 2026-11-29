extends Node3D

## Scatters plants over the ground at startup.
## A spot is kept only when a ray straight down hits the ground node first, so
## nothing lands on paths, parking, the building, benches or tree trunks.
## Plants are split into square chunks, one MultiMesh per chunk and variant, so
## chunks behind the camera or past the draw distance are skipped entirely.

@export var ground: Node3D
@export var plants: Array[PlantSpawn] = []
## Area to scatter over, in world X/Z
@export var area := Rect2(-80, -40, 160, 140)
@export var chunk_size := 25.0
## Multiplies every plant count. Lower it to trade grass thickness for frame rate.
@export_range(0.1, 2.0) var density := 1.0
@export var seed := 1
## Grass bends away from this node
@export var player: Node3D
## Grass and flower materials that get the wind and player position each frame
@export var wind_materials: Array[ShaderMaterial] = []

@export_group("Wind")
## Tip bend in meters at full gust. WeatherManager blends this per weather.
@export var wind_strength := 0.35
## How fast gusts travel across the field
@export var gust_speed := 0.06
## How fast single blades flutter
@export var flutter_speed := 2.3
@export_group("")

var gust_phase := 0.0
var flutter_phase := 0.0

const RAY_TOP = 50.0
const EDGE_DIRECTIONS = 8

var rng := RandomNumberGenerator.new()


func _ready() -> void:
	rng.seed = seed
	# CSG collision is built a frame or two after the scene loads
	await get_tree().physics_frame
	await get_tree().physics_frame
	var space := get_world_3d().direct_space_state
	for spawn in plants:
		scatter(spawn, space)


func _process(delta: float) -> void:
	# Advance the wind here rather than with TIME in the shader, so a speed change
	# from the weather only changes how fast it moves, never where the pattern is
	gust_phase += delta * gust_speed
	flutter_phase += delta * flutter_speed
	for m in wind_materials:
		m.set_shader_parameter("gust_phase", gust_phase)
		m.set_shader_parameter("flutter_phase", flutter_phase)
		m.set_shader_parameter("wind_strength", wind_strength)
		if player:
			m.set_shader_parameter("player_position", player.global_position)


func scatter(spawn: PlantSpawn, space: PhysicsDirectSpaceState3D) -> void:
	var variants := [{"mesh": spawn.mesh, "basis": Basis.IDENTITY, "size": 0}] if spawn.mesh \
		else mesh_variants(spawn.scene)
	if variants.is_empty():
		return
	variants.sort_custom(func(a, b): return a.size < b.size)
	variants = variants.slice(0, spawn.max_variants)
	var centers := []
	for i in spawn.clusters:
		centers.append(random_point(spawn))

	var hits := []
	var tries := 0
	var count := int(spawn.count * density * Settings.grass_density())
	while hits.size() < count and tries < count * 20:
		tries += 1
		var p: Vector2
		if centers.is_empty():
			p = random_point(spawn)
		else:
			var c: Vector2 = centers[rng.randi() % centers.size()]
			p = c + Vector2(rng.randfn(), rng.randfn()) * spawn.cluster_radius
		if p.length() < spawn.min_center_distance + spawn.center_falloff * rng.randf():
			continue
		if spawn.max_center_distance > 0.0 and p.length() > spawn.max_center_distance:
			continue
		var hit = ground_point(space, p)
		if hit == null:
			continue
		if spawn.edge_distance > 0.0 and not near_edge(space, p, spawn.edge_distance):
			continue
		hits.append(hit)

	var spots := []
	for hit in hits:
		spots.append(hit)
		for i in spawn.per_hit - 1:
			spots.append(hit + Vector3(rng.randf_range(-spawn.spread, spawn.spread), 0.0, rng.randf_range(-spawn.spread, spawn.spread)))

	# Group spots by chunk and variant
	var groups := {}
	for i in spots.size():
		var p: Vector3 = spots[i]
		var key := Vector3i(floori(p.x / chunk_size), i % variants.size(), floori(p.z / chunk_size))
		if not groups.has(key):
			groups[key] = []
		groups[key].append(p)

	# Visibility range is measured to the chunk, so pad it by half the chunk's diagonal
	var reach := spawn.visible_distance + chunk_size * 0.71
	var plant_name := spawn.resource_name if spawn.resource_name else spawn.scene.resource_path.get_file().get_basename()
	for key in groups:
		var center := Vector3((key.x + 0.5) * chunk_size, 0.0, (key.z + 0.5) * chunk_size)
		var mine: Array = groups[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = variants[key.y].mesh
		mm.instance_count = mine.size()
		for i in mine.size():
			var s := rng.randf_range(spawn.min_scale, spawn.max_scale)
			var basis: Basis = Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s) * variants[key.y].basis
			mm.set_instance_transform(i, Transform3D(basis, mine[i] - center))
		var instance := MultiMeshInstance3D.new()
		instance.name = "%s_%d_%d_%d" % [plant_name, key.y, key.x, key.z]
		instance.multimesh = mm
		instance.material_override = spawn.material
		instance.position = center
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if spawn.cast_shadow \
			else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		instance.visibility_range_end = reach
		instance.visibility_range_end_margin = 5.0
		add_child(instance)


## Every mesh in the plant scene, with its rotation and scale but not its position,
## since Poly Haven lays variants out side by side
func mesh_variants(scene: PackedScene) -> Array:
	var root := scene.instantiate()
	var out := []
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var t: Transform3D = node.transform
		var parent = node.get_parent()
		while parent != root and parent is Node3D:
			t = parent.transform * t
			parent = parent.get_parent()
		var size := 0
		for s in node.mesh.get_surface_count():
			size += node.mesh.surface_get_array_index_len(s)
		out.append({"mesh": node.mesh, "basis": t.basis, "size": size})
	root.free()
	return out


func random_point(spawn: PlantSpawn) -> Vector2:
	if spawn.max_center_distance > 0.0:
		# Pick inside the allowed ring directly, evenly by area
		var r_min := spawn.min_center_distance
		var r := sqrt(rng.randf_range(r_min * r_min, spawn.max_center_distance * spawn.max_center_distance))
		return Vector2.RIGHT.rotated(rng.randf() * TAU) * r
	return Vector2(rng.randf_range(area.position.x, area.end.x), rng.randf_range(area.position.y, area.end.y))


func ground_point(space: PhysicsDirectSpaceState3D, p: Vector2):
	var from := Vector3(p.x, RAY_TOP, p.y)
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * RAY_TOP * 2.0))
	if hit and hit.collider == ground:
		return hit.position
	return null


## True when the ground drops away within the given distance in any direction
func near_edge(space: PhysicsDirectSpaceState3D, p: Vector2, distance: float) -> bool:
	for i in EDGE_DIRECTIONS:
		var dir := Vector2.RIGHT.rotated(TAU * i / EDGE_DIRECTIONS)
		var from := Vector3(p.x + dir.x * distance, RAY_TOP, p.y + dir.y * distance)
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * RAY_TOP * 2.0)).is_empty():
			return true
	return false
