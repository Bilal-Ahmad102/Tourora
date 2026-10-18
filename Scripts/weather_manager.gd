class_name WeatherManager
extends Node3D

## Seconds to blend from one weather to the next
const BLEND_TIME = 4.0

## cumulus/cirrus: cloud coverage, fog: fog density, sun: sun light energy, wind: wind speed,
## sky: sky dome brightness (also the ambient light), clouds: cloud brightness,
## disk: sun disk brightness, glow: sun haze in the sky and clouds,
## rain/snow/leaves: particle amount ratio (0 = off),
## grass_bend: grass tip bend in meters, gust_speed: how fast gusts cross the field,
## flutter: how fast single blades flutter
const PRESETS = {
	"sunny": {"cumulus": 0.3, "cirrus": 0.2, "fog": 0.0007, "sun": 1.0, "wind": 1.0, "sky": 1.0, "clouds": 0.6, "disk": 30.0, "glow": 1.0, "rain": 0.0, "snow": 0.0, "leaves": 0.0, "grass_bend": 0.3, "gust_speed": 0.05, "flutter": 2.0},
	"cloudy": {"cumulus": 0.8, "cirrus": 0.6, "fog": 0.001, "sun": 0.3, "wind": 3.0, "sky": 0.5, "clouds": 0.3, "disk": 0.0, "glow": 0.1, "rain": 0.0, "snow": 0.0, "leaves": 0.0, "grass_bend": 0.4, "gust_speed": 0.07, "flutter": 2.5},
	"rain": {"cumulus": 0.9, "cirrus": 0.8, "fog": 0.003, "sun": 0.2, "wind": 5.0, "sky": 0.35, "clouds": 0.2, "disk": 0.0, "glow": 0.0, "rain": 0.4, "snow": 0.0, "leaves": 0.0, "grass_bend": 0.55, "gust_speed": 0.1, "flutter": 3.2},
	"storm": {"cumulus": 1.0, "cirrus": 1.0, "fog": 0.004, "sun": 0.1, "wind": 15.0, "sky": 0.2, "clouds": 0.1, "disk": 0.0, "glow": 0.0, "rain": 1.0, "snow": 0.0, "leaves": 0.4, "grass_bend": 0.95, "gust_speed": 0.2, "flutter": 5.0},
	"windy": {"cumulus": 0.55, "cirrus": 0.6, "fog": 0.0008, "sun": 0.85, "wind": 25.0, "sky": 0.9, "clouds": 0.55, "disk": 20.0, "glow": 0.7, "rain": 0.0, "snow": 0.0, "leaves": 1.0, "grass_bend": 1.0, "gust_speed": 0.3, "flutter": 6.5},
	"snow": {"cumulus": 0.85, "cirrus": 0.7, "fog": 0.003, "sun": 0.35, "wind": 2.0, "sky": 0.6, "clouds": 0.5, "disk": 0.0, "glow": 0.2, "rain": 0.0, "snow": 1.0, "leaves": 0.0, "grass_bend": 0.25, "gust_speed": 0.04, "flutter": 1.8},
}

## Emitted on each lightning flash, so thunder can follow it
signal lightning_flashed

@export var sky3d: Sky3D
## Optional VegetationScatter whose grass wind follows the weather
@export var vegetation: Node

var rain: GPUParticles3D
var snow: GPUParticles3D
var leaves: GPUParticles3D
var lightning: DirectionalLight3D
var lightning_timer := Timer.new()
var blend_tween: Tween
var flash_tween: Tween
var current := ""


func _ready() -> void:
	rain = _make_particles(4000, 0.9, Vector3(15, 2, 15), 20.0, 24.0, 0.0, Vector3(0, -9.8, 0),
		QuadMesh.new(), Vector2(0.02, 0.5), Color(0.7, 0.8, 1.0, 0.5), BaseMaterial3D.BILLBOARD_FIXED_Y)
	snow = _make_particles(12000, 8.0, Vector3(20, 5, 20), 1.0, 2.0, 20.0, Vector3.ZERO,
		QuadMesh.new(), Vector2(0.025, 0.025), Color(1, 1, 1, 0.9), BaseMaterial3D.BILLBOARD_ENABLED)
	# Soft round flakes instead of squares
	var flake := GradientTexture2D.new()
	flake.fill = GradientTexture2D.FILL_RADIAL
	flake.fill_from = Vector2(0.5, 0.5)
	flake.fill_to = Vector2(0.5, 0.0)
	flake.gradient = Gradient.new()
	flake.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	snow.draw_pass_1.material.albedo_texture = flake
	leaves = _make_leaves()

	lightning = DirectionalLight3D.new()
	lightning.light_energy = 0.0
	lightning.light_color = Color(0.85, 0.9, 1.0)
	lightning.rotation_degrees = Vector3(-60, 30, 0)
	add_child(lightning)

	lightning_timer.one_shot = true
	lightning_timer.timeout.connect(_on_lightning_timeout)
	add_child(lightning_timer)

	# Clouds drift the same way as the grass, trees and leaves. Sky3D takes the direction the wind
	# comes from, as a compass bearing with north at -Z.
	sky3d.wind_direction = atan2(-LEAF_WIND.x, LEAF_WIND.z)

	set_weather("sunny", 0.0)


func _process(_delta: float) -> void:
	var camera = get_viewport().get_camera_3d()
	if camera:
		global_position = camera.global_position + Vector3(0, 10, 0)


func set_weather(weather: String, duration: float = BLEND_TIME) -> void:
	if not PRESETS.has(weather):
		return
	current = weather
	var preset = PRESETS[weather]

	if blend_tween:
		blend_tween.kill()
	blend_tween = create_tween().set_parallel()
	var dome = sky3d.sky
	blend_tween.tween_property(dome, "cumulus_coverage", preset.cumulus, duration)
	blend_tween.tween_property(dome, "cirrus_coverage", preset.cirrus, duration)
	blend_tween.tween_property(dome, "fog_density", preset.fog, duration)
	blend_tween.tween_property(dome, "sun_light_energy", preset.sun, duration)
	blend_tween.tween_property(dome, "wind_speed", preset.wind, duration)
	if vegetation:
		blend_tween.tween_property(vegetation, "wind_strength", preset.grass_bend, duration)
		blend_tween.tween_property(vegetation, "gust_speed", preset.gust_speed, duration)
		blend_tween.tween_property(vegetation, "flutter_speed", preset.flutter, duration)
	blend_tween.tween_property(dome, "exposure", preset.sky, duration)
	blend_tween.tween_property(dome, "cumulus_intensity", preset.clouds, duration)
	blend_tween.tween_property(dome, "sun_disk_intensity", preset.disk, duration)
	blend_tween.tween_property(dome, "atm_sun_mie_intensity", preset.glow, duration)
	blend_tween.tween_property(dome, "cumulus_mie_intensity", preset.glow, duration)
	_fade_particles(rain, preset.rain, duration)
	_fade_particles(snow, preset.snow, duration)
	_fade_particles(leaves, preset.leaves, duration)

	if weather == "storm":
		lightning_timer.start(randf_range(4.0, 12.0))
	else:
		lightning_timer.stop()


func _fade_particles(particles: GPUParticles3D, ratio: float, duration: float) -> void:
	if ratio > 0.0:
		particles.emitting = true
	blend_tween.tween_property(particles, "amount_ratio", ratio, duration)
	if ratio == 0.0:
		blend_tween.tween_callback(func(): particles.emitting = false).set_delay(duration)


func _on_lightning_timeout() -> void:
	if current != "storm":
		return
	if flash_tween:
		flash_tween.kill()
	lightning_flashed.emit()
	flash_tween = create_tween()
	flash_tween.tween_property(lightning, "light_energy", 4.0, 0.05)
	flash_tween.tween_property(lightning, "light_energy", 0.0, 0.1)
	if randf() < 0.5:
		flash_tween.tween_property(lightning, "light_energy", 2.0, 0.05)
	flash_tween.tween_property(lightning, "light_energy", 0.0, 0.3)
	lightning_timer.start(randf_range(4.0, 12.0))


func _make_particles(amount: int, lifetime: float, box: Vector3, speed_min: float, speed_max: float,
		spread: float, gravity: Vector3, mesh: QuadMesh, size: Vector2, color: Color,
		billboard: BaseMaterial3D.BillboardMode) -> GPUParticles3D:
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = box
	process.direction = Vector3.DOWN
	process.spread = spread
	process.initial_velocity_min = speed_min
	process.initial_velocity_max = speed_max
	process.gravity = gravity

	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = color
	material.billboard_mode = billboard
	mesh.size = size
	mesh.material = material

	var particles := GPUParticles3D.new()
	particles.amount = amount
	particles.lifetime = lifetime
	particles.preprocess = lifetime
	particles.process_material = process
	particles.draw_pass_1 = mesh
	particles.visibility_aabb = AABB(Vector3(-30, -30, -30), Vector3(60, 60, 60))
	particles.emitting = false
	particles.amount_ratio = 0.0
	add_child(particles)
	return particles


## Downwind direction on the ground, matching wind_direction on the grass materials
const LEAF_WIND = Vector3(1.0, 0.0, 0.35)


## Small leaves that fly downwind past the camera, tumbling as they go
func _make_leaves() -> GPUParticles3D:
	var wind := LEAF_WIND.normalized()
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = Vector3(14, 1.5, 14)
	process.direction = wind + Vector3(0, 0.05, 0)
	process.spread = 15.0
	process.initial_velocity_min = 6.0
	process.initial_velocity_max = 11.0
	process.gravity = Vector3(0, -0.6, 0)
	process.scale_min = 0.7
	process.scale_max = 1.5
	process.turbulence_enabled = true
	process.turbulence_noise_strength = 1.5
	process.turbulence_noise_scale = 4.0
	process.turbulence_influence_min = 0.1
	process.turbulence_influence_max = 0.3
	# Each leaf picks a random color along this ramp: fresh green to dry brown
	var colors := Gradient.new()
	colors.offsets = PackedFloat32Array([0.0, 0.35, 0.65, 1.0])
	colors.colors = PackedColorArray([Color(0.25, 0.4, 0.1), Color(0.55, 0.55, 0.15), Color(0.6, 0.4, 0.12), Color(0.4, 0.25, 0.1)])
	var ramp := GradientTexture1D.new()
	ramp.gradient = colors
	process.color_initial_ramp = ramp

	var material := ShaderMaterial.new()
	material.shader = preload("res://Materials/leaf.gdshader")
	var mesh := _leaf_mesh()
	mesh.surface_set_material(0, material)

	var particles := GPUParticles3D.new()
	particles.amount = 800
	particles.lifetime = 4.0
	particles.process_material = process
	particles.draw_pass_1 = mesh
	particles.visibility_aabb = AABB(Vector3(-40, -15, -40), Vector3(80, 30, 80))
	particles.emitting = false
	particles.amount_ratio = 0.0
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(particles)
	# Upwind of the camera and down near the ground (this node sits 10 m above the camera)
	particles.position = -wind * 15.0 + Vector3(0, -9.0, 0)
	return particles


## An 8 cm leaf: a tapered oval with a raised center vein, so it catches light as it tumbles
func _leaf_mesh() -> ArrayMesh:
	const LENGTH = 0.08
	const WIDTH = 0.04
	const STEPS = 6
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Every vertex faces up; the shader is double-sided and rotates the normal with the leaf
	st.set_normal(Vector3.UP)
	for i in STEPS:
		var t0 := float(i) / STEPS
		var t1 := float(i + 1) / STEPS
		var x0 := (t0 - 0.5) * LENGTH
		var x1 := (t1 - 0.5) * LENGTH
		var w0 := WIDTH * 0.5 * pow(sin(PI * t0), 0.8)
		var w1 := WIDTH * 0.5 * pow(sin(PI * t1), 0.8)
		var c0 := Vector3(x0, 0.003, 0)
		var c1 := Vector3(x1, 0.003, 0)
		for side in [-1.0, 1.0]:
			st.add_vertex(c0)
			st.add_vertex(Vector3(x0, 0, w0 * side))
			st.add_vertex(c1)
			st.add_vertex(c1)
			st.add_vertex(Vector3(x0, 0, w0 * side))
			st.add_vertex(Vector3(x1, 0, w1 * side))
	return st.commit()
