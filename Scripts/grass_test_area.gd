extends Node3D

## Dev test field for the grass blade look (Story 005). Builds a flat meadow in code: the left half
## (x < 0) with the original blades on Materials/grass.gdshader, the right half (x > 0) with the
## GodotGrass blades on Materials/spatial_veg_grass_blade.gdshader, so one screenshot shows both.
## Optional command-line user args (after "--"): sun=<elevation degrees>, wind=<0.1 to 1>,
## stand=<x>,<z> to keep the player on the grass there, so blades lie down around it,
## snow=<0 to 1> to set the snow_cover shader global.

@export var field_radius := 30.0
## Clumps per square meter, as on Deosai's near layer
@export var density := 10.5
@export var sun_elevation := 35.0
@export var wind_strength := 0.3
@export var gust_speed := 0.05
@export var flutter_speed := 2.0

var gust_phase := 0.0
var flutter_phase := 0.0
var materials: Array[ShaderMaterial] = []
var player: Node3D
var stand_at := Vector2.INF


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		if kv.size() == 2 and kv[0] == "sun":
			sun_elevation = float(kv[1])
		elif kv.size() == 2 and kv[0] == "wind":
			wind_strength = float(kv[1])
		elif kv.size() == 2 and kv[0] == "snow":
			RenderingServer.global_shader_parameter_set("snow_cover", float(kv[1]))
		elif kv.size() == 2 and kv[0] == "stand":
			var xz := kv[1].split(",")
			stand_at = Vector2(float(xz[0]), float(xz[1]))
	_add_sky_and_sun()
	_add_ground()
	var noise := FastNoiseLite.new()
	var wind_tex := NoiseTexture2D.new()
	wind_tex.width = 256
	wind_tex.height = 256
	wind_tex.seamless = true
	wind_tex.noise = noise
	var old_mesh := _clump(GrassClumpMesh.Shape.CURVED, _material(load("res://Materials/grass.gdshader"), wind_tex, 0.5))
	var new_mesh := _clump(GrassClumpMesh.Shape.GODOT_HIGH, _material(load("res://Materials/spatial_veg_grass_blade.gdshader"), wind_tex, 0.5))
	_scatter(old_mesh, -1.0)
	_scatter(new_mesh, 1.0)
	player = Node3D.new()
	player.name = "Player"
	add_child(player)
	var camera := Camera3D.new()
	camera.far = 500.0
	add_child(camera)
	camera.look_at_from_position(Vector3(0.0, 1.6, 14.0), Vector3(0.0, 0.6, 0.0))
	camera.make_current()


func _process(delta: float) -> void:
	gust_phase += delta * gust_speed
	flutter_phase += delta * flutter_speed
	if stand_at.is_finite():
		player.global_position = Vector3(stand_at.x, 0.0, stand_at.y)
	for m in materials:
		m.set_shader_parameter("gust_phase", gust_phase)
		m.set_shader_parameter("flutter_phase", flutter_phase)
		m.set_shader_parameter("wind_strength", wind_strength)
		m.set_shader_parameter("player_position", player.global_position)


func _material(shader: Shader, wind_tex: Texture2D, bend_scale: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader
	# Deosai's palette
	m.set_shader_parameter("base_color", Color(0.22, 0.2, 0.08))
	m.set_shader_parameter("tip_color", Color(0.62, 0.55, 0.22))
	m.set_shader_parameter("dry_tip_color", Color(0.82, 0.62, 0.3))
	m.set_shader_parameter("dry_amount", 0.6)
	m.set_shader_parameter("dead_amount", 0.15)
	m.set_shader_parameter("dead_color", Color(0.55, 0.38, 0.2))
	m.set_shader_parameter("root_ao", 0.55)
	m.set_shader_parameter("fade_start", 55.0)
	m.set_shader_parameter("fade_end", 70.0)
	m.set_shader_parameter("wind_noise", wind_tex)
	m.set_shader_parameter("bend_scale", bend_scale)
	m.set_shader_parameter("wind_strength", wind_strength)
	materials.append(m)
	return m


func _clump(shape: GrassClumpMesh.Shape, material: Material) -> GrassClumpMesh:
	# Deosai's near clump (scenes/deosai.tscn grass_clump)
	var mesh := GrassClumpMesh.new()
	mesh.blade_shape = shape
	mesh.blades = 16
	mesh.segments = 3
	mesh.radius = 0.2
	mesh.min_height = 0.35
	mesh.max_height = 0.6
	# The GodotGrass blade tapers in a straight line, so it starts wider to look as full
	mesh.min_width = 0.02 if shape == GrassClumpMesh.Shape.CURVED else 0.03
	mesh.max_width = 0.035 if shape == GrassClumpMesh.Shape.CURVED else 0.05
	mesh.max_lean = 0.15
	mesh.material = material
	return mesh


## Fills one half of the field with clumps; side is -1 for x < 0 and 1 for x > 0
func _scatter(mesh: Mesh, side: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var transforms: Array[Transform3D] = []
	var count := int(density * field_radius * field_radius * PI * 0.5)
	for i in count:
		var p := Vector2.RIGHT.rotated(rng.randf() * PI - PI * 0.5) * field_radius * sqrt(rng.randf())
		var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.7, 1.3))
		transforms.append(Transform3D(basis, Vector3(p.x * side, 0.0, p.y)))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _add_ground() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * 400.0
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.3, 0.26, 0.12)
	m.roughness = 1.0
	plane.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = plane
	add_child(mi)


func _add_sky_and_sun() -> void:
	var sky_material := ProceduralSkyMaterial.new()
	var sky := Sky.new()
	sky.sky_material = sky_material
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.name = "SunLight"
	sun.rotation_degrees = Vector3(-sun_elevation, 200.0, 0.0)
	sun.shadow_enabled = true
	add_child(sun)
