extends Node3D

## Snow that builds up on the ground while it snows and melts away after, plus footprints
## the player leaves in it. Sets the snow_cover shader global used by the ground and grass.

@export var weather: WeatherManager
@export var player: CharacterBody3D

## Seconds of full snowfall to go from bare ground to fully covered
const BUILD_TIME = 150.0
## Seconds for full cover to melt once it stops snowing
const MELT_TIME = 30.0
## Meters walked between one footprint and the next
const STRIDE = 0.65
## Meters between the centers of the left and right foot
const FOOT_GAP = 0.22
const FOOT_SIZE = Vector3(0.13, 0.5, 0.3)
const MAX_PRINTS = 300
## Seconds of snowfall it takes to fill a footprint back in
const FILL_TIME = 60.0
const ALBEDO = preload("res://Assets/Textures/footprint/footprint_albedo.png")
const NORMAL = preload("res://Assets/Textures/footprint/footprint_normal.png")

var cover := 0.0
var last_step: Vector3
var left_foot := true
var prints: Array[Decal] = []


func _ready() -> void:
	last_step = player.global_position
	RenderingServer.global_shader_parameter_set("snow_cover", 0.0)


func _process(delta: float) -> void:
	var snowfall: float = weather.snow.amount_ratio if weather.snow.emitting else 0.0
	if snowfall > 0.05:
		cover = minf(cover + delta * snowfall / BUILD_TIME, 1.0)
	else:
		cover = maxf(cover - delta / MELT_TIME, 0.0)
	RenderingServer.global_shader_parameter_set("snow_cover", cover)

	_step()

	# Old prints fill back in while it snows, and all of them go once the snow melts
	var visible_prints := clampf((cover - 0.15) / 0.3, 0.0, 1.0)
	for i in range(prints.size() - 1, -1, -1):
		var decal := prints[i]
		var fill: float = decal.get_meta("fill") + delta * snowfall / FILL_TIME
		decal.set_meta("fill", fill)
		decal.modulate.a = visible_prints * (1.0 - fill)
		if fill >= 1.0 or cover == 0.0:
			decal.queue_free()
			prints.remove_at(i)


## Drops a print each stride, alternating feet, while the player walks on snowy ground
func _step() -> void:
	var pos := player.global_position
	var moved := Vector3(pos.x - last_step.x, 0.0, pos.z - last_step.z)
	if moved.length() > STRIDE * 4.0:
		# Teleported or respawned: start a fresh trail
		last_step = pos
		return
	if moved.length() < STRIDE or not player.is_on_floor():
		return
	last_step = pos
	if cover < 0.15:
		return

	var forward := moved.normalized()
	var right := forward.cross(Vector3.UP) * FOOT_GAP * 0.5
	var decal := Decal.new()
	decal.size = FOOT_SIZE
	decal.texture_albedo = ALBEDO
	decal.texture_normal = NORMAL
	decal.distance_fade_enabled = true
	decal.distance_fade_begin = 25.0
	decal.distance_fade_length = 10.0
	decal.set_meta("fill", 0.0)
	add_child(decal)
	decal.global_position = pos + (-right if left_foot else right)
	# The texture's toe points along the decal's -Z
	decal.global_basis = Basis.looking_at(forward, Vector3.UP)
	left_foot = not left_foot

	prints.append(decal)
	if prints.size() > MAX_PRINTS:
		prints.pop_front().queue_free()
