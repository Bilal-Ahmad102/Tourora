class_name BabusarGrass
extends Node3D

## Short alpine grass and flowers on the Babusar terrain. The meadows are far too big to cover,
## so square patches are kept filled in a circle around the camera. A patch is filled once, from
## the terrain's grass density, when it comes into range, and dropped when it leaves.
## Exposes wind_strength, gust_speed and flutter_speed like VegetationScatter, so WeatherManager
## can blend them per weather.

@export var terrain: BabusarTerrain
## Plants to keep around the camera: each a mesh with its material and how many per square
## meter on full meadow
@export var meshes: Array[Mesh] = []
@export var densities: PackedFloat32Array = []
@export var patch_size := 10.0
@export var radius := 32.0
## Patches filled per frame at most, so walking never hitches
@export var patches_per_frame := 3
## Grass bends away from this node
@export var player: Node3D
@export var wind_materials: Array[ShaderMaterial] = []
## Plants within this many meters of water get custom data (1 at the water's edge, 0 at this
## distance) for the grass shader's wet_green tint. 0 leaves custom data off. The terrain
## stores water distance only up to 25.5 m.
@export var wet_reach := 0.0

@export_group("Distance layers")
## Coarser, wider clumps for the far ring, matching entries of meshes (an entry missing here
## keeps that mesh near-only). Empty keeps the single layer: every plant is drawn from meshes.
## With entries, each patch holds far_density_scale of its plants as these clumps out to radius,
## and the rest as the full meshes while the patch is within near_full_radius.
@export var far_meshes: Array[Mesh] = []
## Share of the plants drawn as far clumps (0 to 1). Only used when far_meshes is set.
@export_range(0.0, 1.0) var far_density_scale := 1.0
## Meters from the camera within which patches also get the full near clumps and the stones
@export var near_full_radius := 25.0
## Also drives gust_phase and wind_strength on the terrain's materials, for the far grass layer
## in the terrain shader (far_grass). Off leaves the terrain alone.
@export var sync_terrain_wind := false
@export_group("")

@export_group("Stones")
## Small stones and grit scattered on bare ground and the parking area, from this model
@export var pebble_model: PackedScene
@export var pebble_material: Material
## Stones per square meter on fully bare ground
@export var pebble_density := 9.0
## Dry grass tufts per square meter between the stones on bare ground, from meshes[0]
@export var tuft_density := 0.5
@export_group("")

var pebble_mesh: Mesh

@export_group("Wind")
@export var wind_strength := 0.3
@export var gust_speed := 0.05
@export var flutter_speed := 2.0
@export_group("")

var gust_phase := 0.0
var flutter_phase := 0.0
var patches := {}
## Patches that also have their near layer, by key. Only used with far_meshes.
var near_patches := {}

## Which plants a patch fill makes: all of them (single layer), the far clumps, or the rest
enum Layer { ALL, FAR, NEAR }


func _ready() -> void:
	if pebble_model:
		# Fit the scanned stone into a 1 m box resting on its middle
		var part: Array = ModelParts.load_parts(pebble_model, 150)[0]
		var box: AABB = part[1] * part[0].get_aabb()
		var fit := 1.0 / box.get_longest_axis_size()
		var to_unit: Transform3D = Transform3D(Basis.from_scale(Vector3.ONE * fit), -box.get_center() * fit) * part[1]
		var st := SurfaceTool.new()
		st.append_from(part[0], 0, to_unit)
		pebble_mesh = st.commit()


func _process(delta: float) -> void:
	gust_phase += delta * gust_speed
	flutter_phase += delta * flutter_speed
	# Flags read the wind from NatureMaterials, which the grass wind drives on other maps
	NatureMaterials.wind = wind_strength
	for m in wind_materials:
		m.set_shader_parameter("gust_phase", gust_phase)
		m.set_shader_parameter("flutter_phase", flutter_phase)
		m.set_shader_parameter("wind_strength", wind_strength)
		if player:
			m.set_shader_parameter("player_position", player.global_position)

	var camera := get_viewport().get_camera_3d()
	if not camera or not terrain or not terrain.near_heights.size():
		return
	var center := Vector2(camera.global_position.x, camera.global_position.z)
	var reach := radius + patch_size
	for key in patches.keys():
		if center.distance_to((Vector2(key) + Vector2(0.5, 0.5)) * patch_size) > reach + patch_size:
			for node in patches[key]:
				node.queue_free()
			patches.erase(key)
	var tiered := not far_meshes.is_empty()
	if tiered:
		_update_near(center)
	var wanted := []
	var r := ceili(reach / patch_size)
	var c := Vector2i(floori(center.x / patch_size), floori(center.y / patch_size))
	for z in range(c.y - r, c.y + r + 1):
		for x in range(c.x - r, c.x + r + 1):
			var key := Vector2i(x, z)
			var d := center.distance_to((Vector2(key) + Vector2(0.5, 0.5)) * patch_size)
			var corner := Vector2(key) * patch_size
			# Past the near grid the terrain's heights and cover repeat its edge, so plants would float
			var on_grid := terrain.on_near_grid(corner.x, corner.y) and terrain.on_near_grid(corner.x + patch_size, corner.y + patch_size)
			if d < reach and on_grid and not patches.has(key):
				wanted.append([d, key])
	wanted.sort_custom(func(a, b): return a[0] < b[0])
	for i in mini(patches_per_frame, wanted.size()):
		patches[wanted[i][1]] = _fill(wanted[i][1], Layer.FAR if tiered else Layer.ALL)


## Adds the near layer to patches that came within near_full_radius, and drops it from those
## that left, so walking never pops a whole patch at the edge
func _update_near(center: Vector2) -> void:
	var wanted := []
	for key in patches.keys():
		var d := center.distance_to((Vector2(key) + Vector2(0.5, 0.5)) * patch_size)
		if near_patches.has(key):
			if d > near_full_radius + patch_size:
				_drop_near(key)
		elif d < near_full_radius:
			wanted.append([d, key])
	wanted.sort_custom(func(a, b): return a[0] < b[0])
	for i in mini(patches_per_frame, wanted.size()):
		near_patches[wanted[i][1]] = _fill(wanted[i][1], Layer.NEAR)


func _drop_near(key: Vector2i) -> void:
	for node in near_patches.get(key, []):
		node.queue_free()
	near_patches.erase(key)


## Fills a patch. With far_meshes set it is called twice per patch, once per layer, and both
## calls walk the same candidate plants (a random sequence per mesh, always drawing the same
## numbers) so each plant lands in exactly one layer.
func _fill(key: Vector2i, layer := Layer.ALL) -> Array:
	var nodes := []
	var origin := Vector2(key) * patch_size
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	for m in meshes.size():
		var far_mesh: Mesh = far_meshes[m] if m < far_meshes.size() else null
		if layer == Layer.FAR and far_mesh == null:
			continue
		if layer != Layer.ALL:
			rng.seed = hash([key, m])
		var tries := int(densities[m] * patch_size * patch_size)
		var transforms: Array[Transform3D] = []
		var wets: PackedFloat32Array = []
		for i in tries:
			var p := origin + Vector2(rng.randf(), rng.randf()) * patch_size
			var cover := terrain.cover_at(p.x, p.y)
			# Thinner toward the edge of each meadow, none on rock, snow, road or gravel
			if rng.randf() > cover.b * cover.b * 1.4:
				continue
			var is_far := layer != Layer.ALL and far_mesh != null and rng.randf() < far_density_scale
			var s := rng.randf_range(0.7, 1.3)
			var angle := rng.randf() * TAU
			if (layer == Layer.FAR and not is_far) or (layer == Layer.NEAR and is_far):
				continue
			var y := terrain.height_at(p.x, p.y)
			var basis := Basis(Vector3.UP, angle).scaled(Vector3.ONE * s)
			transforms.append(Transform3D(basis, Vector3(p.x - origin.x, y, p.y - origin.y)))
			if wet_reach > 0.0:
				wets.append(1.0 - clampf(terrain.ground_at(p.x, p.y).b / wet_reach, 0.0, 1.0))
		if transforms.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = wet_reach > 0.0
		mm.mesh = far_mesh if layer == Layer.FAR else meshes[m]
		mm.instance_count = transforms.size()
		for i in transforms.size():
			mm.set_instance_transform(i, transforms[i])
			if wet_reach > 0.0:
				mm.set_instance_custom_data(i, Color(wets[i], 0.0, 0.0))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.position = Vector3(origin.x, 0.0, origin.y)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		nodes.append(mi)
	if pebble_mesh and layer != Layer.FAR:
		nodes.append_array(_fill_bare(key, rng))
	return nodes


## Stones of many sizes on bare shale and the parking area, and dry tufts between them
func _fill_bare(key: Vector2i, rng: RandomNumberGenerator) -> Array:
	var origin := Vector2(key) * patch_size
	var stones: Array[Transform3D] = []
	var tufts: Array[Transform3D] = []
	for i in int(pebble_density * patch_size * patch_size):
		var p := origin + Vector2(rng.randf(), rng.randf()) * patch_size
		var cover := terrain.cover_at(p.x, p.y)
		var ground := terrain.ground_at(p.x, p.y)
		# Bare where shale or the parking area is; never on the asphalt
		var bare := maxf(cover.a, 1.0 - clampf(ground.g / 3.0, 0.0, 1.0)) * (1.0 - cover.b * 0.7)
		if ground.r < 4.2 or rng.randf() > bare:
			continue
		var y := terrain.height_at(p.x, p.y)
		var size := 0.05 + pow(rng.randf(), 4.0) * 0.4
		var basis := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.3, 0.3))
		basis = basis.scaled(Vector3(rng.randf_range(0.8, 1.6), rng.randf_range(0.3, 0.7), rng.randf_range(0.8, 1.6)) * size)
		stones.append(Transform3D(basis, Vector3(p.x - origin.x, y - size * 0.12, p.y - origin.y)))
		if meshes.size() and rng.randf() < tuft_density / pebble_density * 3.0 and cover.a > 0.3:
			var s := rng.randf_range(0.35, 0.7)
			tufts.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), Vector3(p.x - origin.x, y, p.y - origin.y)))
	var nodes := []
	for set in [[stones, pebble_mesh, pebble_material], [tufts, meshes[0] if meshes.size() else null, null]]:
		var list: Array[Transform3D] = set[0]
		if list.is_empty() or set[1] == null:
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = set[1]
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = set[2]
		mi.position = Vector3(origin.x, 0.0, origin.y)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		nodes.append(mi)
	return nodes
