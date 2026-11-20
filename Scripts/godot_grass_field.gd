class_name GodotGrassField
extends Node3D

## Grass in the style of GodotGrass (github.com/2Retr0/GodotGrass, MIT, (c) 2024 Ethan Truong; see
## Materials/LICENSE-GodotGrass.txt): one blade per MultiMesh instance, in square tiles that follow
## the player out to map_radius. Tile LOD is the repo's main.gd: five shared MultiMeshes with
## fewer, cruder blades the further the tile, rebuilt when density changes. The shader
## (Materials/spatial_veg_godot_grass.gdshader) lifts blades onto the terrain and hides them where
## the terrain has no grass.
## Exposes the wind from a source node (the map's BabusarGrass, which WeatherManager drives), so
## the weather bends this grass too.

const BLADE_HIGH := preload("res://Assets/Grass/grass_high.obj")
const BLADE_LOW := preload("res://Assets/Grass/grass_low.obj")
const SHADER := preload("res://Materials/spatial_veg_godot_grass.gdshader")

@export var terrain: BabusarTerrain
@export var player: Node3D
## Node with wind_strength and gust_speed, as BabusarGrass has. Sunny is a wind_speed of 1.
@export var wind_source: Node
## wind_strength that counts as the repo's default wind (wind_speed 1)
@export var reference_wind := 0.3
@export var tile_size := 5.0
@export var map_radius := 200.0
## Tile distance (m) up to which each LOD row applies, and that row's density. The last row
## runs out to map_radius.
@export var lod_distances := PackedFloat32Array([12.0, 40.0, 70.0, 100.0])
@export var lod_densities := PackedFloat32Array([1.0, 0.5, 0.25, 0.1, 0.02])
## Tiles sit at the height under the player and the shader lifts each blade onto the ground, so
## the cull box is widened by this much to keep blades on hills from being culled (m)
@export var relief_margin := 60.0

@export_group("Colors")
@export var base_color := Color(0.05, 0.2, 0.01)
@export var tip_color := Color(0.5, 0.5, 0.1)
@export var subsurface_color := Color(1.0, 0.75, 0.1)
@export var clumping_factor := 0.5

var material: ShaderMaterial
var tiles: Array = []
var previous_tile := Vector2i(1 << 30, 0)
var wind_time_direction := 0.0
var wind_time_strength := 0.0
var density := -1.0


func _ready() -> void:
	add_to_group("hide_from_minimap")
	material = _make_material()
	if terrain and terrain.materials.size():
		var ground: ShaderMaterial = terrain.materials[0]
		material.set_shader_parameter("height_map", ground.get_shader_parameter("height_map"))
		material.set_shader_parameter("height_spacing", terrain.near_spacing)
		material.set_shader_parameter("height_res", terrain.res)
		material.set_shader_parameter("near_splat_b", ground.get_shader_parameter("near_splat_b"))
	_make_tiles()
	Settings.changed.connect(_apply_density)
	_apply_density()


func _process(delta: float) -> void:
	var wind := 1.0
	var gust := 1.0
	if wind_source:
		wind = clampf(wind_source.wind_strength / reference_wind, 0.05, 5.0)
		gust = wind_source.gust_speed / 0.05
	wind_time_direction += delta * wind
	wind_time_strength += delta * gust
	material.set_shader_parameter("wind_speed", wind)
	material.set_shader_parameter("wind_time_direction", wind_time_direction)
	material.set_shader_parameter("wind_time_strength", wind_time_strength)
	var target := _target()
	if player:
		material.set_shader_parameter("player_position", player.global_position)
	# Move the tiles when the target crosses into a new tile, so LOD follows it
	var id := Vector2i(floori((target.x + tile_size * 0.5) / tile_size), floori((target.z + tile_size * 0.5) / tile_size))
	if id != previous_tile:
		previous_tile = id
		var y := terrain.height_at(target.x, target.z) if terrain else 0.0
		for tile in tiles:
			tile[0].global_position = Vector3(tile[1].x + id.x * tile_size, y, tile[1].y + id.y * tile_size)


func _target() -> Vector3:
	var camera := get_viewport().get_camera_3d()
	if player:
		return player.global_position
	return camera.global_position if camera else Vector3.ZERO


func _make_material() -> ShaderMaterial:
	var clump := FastNoiseLite.new()
	clump.noise_type = FastNoiseLite.TYPE_CELLULAR
	var clump_tex := NoiseTexture2D.new()
	clump_tex.width = 256
	clump_tex.height = 256
	clump_tex.seamless = true
	clump_tex.noise = clump
	var wind := FastNoiseLite.new()
	wind.noise_type = FastNoiseLite.TYPE_PERLIN
	wind.frequency = 0.0275
	wind.fractal_gain = 0.1
	wind.domain_warp_enabled = true
	wind.domain_warp_amplitude = 20.0
	wind.domain_warp_frequency = 0.005
	var wind_tex := NoiseTexture2D.new()
	wind_tex.seamless = true
	wind_tex.noise = wind
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("clump_noise", clump_tex)
	m.set_shader_parameter("wind_noise", wind_tex)
	m.set_shader_parameter("clumping_factor", clumping_factor)
	m.set_shader_parameter("base_color", base_color)
	m.set_shader_parameter("tip_color", tip_color)
	m.set_shader_parameter("subsurface_scattering_color", subsurface_color)
	return m


## One MultiMeshInstance3D per tile within map_radius; their MultiMeshes are set by LOD
func _make_tiles() -> void:
	var r := int(map_radius / tile_size)
	for i in range(-r, r):
		for j in range(-r, r):
			var offset := Vector2(i, j) * tile_size
			if offset.length() > map_radius:
				continue
			var instance := MultiMeshInstance3D.new()
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			instance.material_override = material
			instance.extra_cull_margin = relief_margin
			add_child(instance)
			tiles.append([instance, offset])


func _apply_density() -> void:
	var amount: float = Settings.grass_amount
	if is_equal_approx(amount, density):
		return
	density = amount
	var rows: Array[MultiMesh] = []
	for k in lod_densities.size():
		var row_density: float = lod_densities[k] * density
		# The farthest row never goes quite to nothing unless the slider is at zero
		if k == lod_densities.size() - 1:
			row_density = lod_densities[k] * (1.0 if density > 0.0 else 0.0)
		rows.append(_make_multimesh(row_density, BLADE_HIGH if k < 2 else BLADE_LOW))
	for tile in tiles:
		var distance: float = tile[1].length()
		var k := lod_distances.size()
		for d in lod_distances.size():
			if distance < lod_distances[d]:
				k = d
				break
		tile[0].multimesh = rows[k]


## Blades laid out in a jittered grid across one tile, as the repo's create_grass_multimesh does
func _make_multimesh(row_density: float, mesh: Mesh) -> MultiMesh:
	var row_size := ceili(tile_size * lerpf(0.0, 10.0, row_density))
	var multimesh := MultiMesh.new()
	multimesh.mesh = mesh
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.instance_count = row_size * row_size
	var jitter := tile_size / float(maxi(row_size, 1)) * 0.5 * 0.9
	for i in row_size:
		for j in row_size:
			var at := Vector3(i / float(row_size) - 0.5, 0.0, j / float(row_size) - 0.5) * tile_size
			var shift := Vector3(randf_range(-jitter, jitter), 0.0, randf_range(-jitter, jitter))
			multimesh.set_instance_transform(i + j * row_size, Transform3D(Basis(), at + shift))
	return multimesh
