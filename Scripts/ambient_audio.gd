extends Node

## Background sound for the headland: the sea on the cliffs, wind, rain, birds and gulls by day,
## insects by night, and thunder after each lightning flash. Volumes follow the weather and time of day.

@export var sky: Sky3D
@export var weather: WeatherManager
## The headland. Its outline is the cliff edge, used to make the sea quieter further inland.
## Leave empty on maps without a coast to mute the sea and gulls.
@export var coast: CSGPolygon3D
## Off on maps without grass, such as the Bistro
@export var grass_wind := true
## Ground with streams and lakes: running water plays near them. Leave empty to mute the water.
@export var terrain: BabusarTerrain
## Water on ground lower than this counts as lakeshore and plays softer, as still water doesn't
## babble like a stream. The default treats all water as streams.
@export var river_min_height := -1000000.0
## Countryside birds by day and crickets by night. Off for streets and high mountains, where they don't belong.
@export var countryside := true
## The map's own background by day and by night: a street, a bazaar, marmots. Leave empty to mute.
## Recordings are levelled to the layers above (Assets/Audio/CREDITS.txt), so they play at 0 dB.
@export var local_day: AudioStream
@export var local_night: AudioStream

## Seconds for a layer to fade fully in or out
const FADE = 4.0
## Sea is at full volume within NEAR_SEA metres of the cliff edge,
## fading to INLAND_VOLUME at FAR_SEA metres inland
const NEAR_SEA = 5.0
const FAR_SEA = 50.0
const INLAND_VOLUME = 0.25
## Running water is at full volume within NEAR_WATER metres, silent from FAR_WATER (the most
## water distance the terrain stores), and at LAKE_VOLUME beside a lake
const NEAR_WATER = 3.0
const FAR_WATER = 25.0
const LAKE_VOLUME = 0.3
## File and loudness offset in dB for each looping layer, so the recordings sit at similar levels
const LAYERS = {
	"ocean": ["ocean_cliff.ogg", -2.0],
	"wind_grass": ["wind_grass.ogg", 10.0],
	"wind_strong": ["wind_strong.ogg", 0.0],
	"rain": ["rain.ogg", 9.0],
	"birds": ["birds.ogg", 8.0],
	"gulls": ["gulls.ogg", -4.0],
	"night": ["night.ogg", -4.0],
	"water": ["stream.ogg", 0.0],
}
## The two thunderclaps of Audeption's "Heavy thunderstorm with rain" (Freesound 698811, CC0)
const THUNDER = [
	preload("res://Assets/Audio/thunder_storm_1.ogg"),
	preload("res://Assets/Audio/thunder_storm_2.ogg"),
]

var players := {}
## Current volume of each layer, 0 to 1
var levels := {}
var thunder := AudioStreamPlayer.new()


func _ready() -> void:
	for layer in LAYERS:
		var player := AudioStreamPlayer.new()
		player.stream = load("res://Assets/Audio/" + LAYERS[layer][0])
		player.volume_db = -80.0
		add_child(player)
		# Start each loop at a random point so the layers don't line up the same way every time
		player.play(randf() * player.stream.get_length())
		players[layer] = player
		levels[layer] = 0.0
	_add_local("local_day", local_day)
	_add_local("local_night", local_night)
	# Picks one of the thunder recordings at a slightly random pitch on each play
	var thunders := AudioStreamRandomizer.new()
	for clip in THUNDER:
		thunders.add_stream(-1, clip)
	thunders.random_pitch = 1.15
	thunder.stream = thunders
	thunder.max_polyphony = 3
	thunder.volume_db = -6.0
	add_child(thunder)
	weather.lightning_flashed.connect(_on_lightning)


func _process(delta: float) -> void:
	var preset: Dictionary = WeatherManager.PRESETS.get(weather.current, WeatherManager.PRESETS.sunny)
	var hour := sky.current_time
	var day := smoothstep(5.0, 7.0, hour) * (1.0 - smoothstep(19.0, 21.0, hour))
	var strong_wind := clampf((preset.wind - 3.0) / 15.0, 0.0, 1.0)
	var wet := clampf(preset.rain * 2.0 + preset.snow, 0.0, 1.0)
	var sea := _sea_nearness()
	var targets := {
		"ocean": (0.7 + 0.3 * strong_wind) * sea,
		"wind_grass": (0.4 + 0.6 * clampf(preset.wind / 5.0, 0.0, 1.0)) if grass_wind else 0.0,
		"wind_strong": strong_wind,
		"rain": sqrt(preset.rain),
		"birds": day * (1.0 - wet) * (1.0 - 0.7 * strong_wind) if countryside else 0.0,
		"gulls": day * (1.0 - wet) * 0.8 * sea,
		"night": (1.0 - day) * (1.0 - wet) if countryside else 0.0,
		"water": _water_nearness(),
		# Rain masks the place a little but doesn't silence it
		"local_day": day * (1.0 - 0.5 * wet),
		"local_night": (1.0 - day) * (1.0 - 0.5 * wet),
	}
	for layer in players:
		var offset: float = LAYERS[layer][1] if LAYERS.has(layer) else 0.0
		levels[layer] = move_toward(levels[layer], targets[layer], delta / FADE)
		players[layer].volume_db = maxf(linear_to_db(levels[layer]), -80.0) + offset


## Adds a looping local layer when the map sets one
func _add_local(layer: String, stream: AudioStream) -> void:
	if not stream:
		return
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = -80.0
	add_child(player)
	player.play(randf() * stream.get_length())
	players[layer] = player
	levels[layer] = 0.0


## 1 near the cliff edge, down to INLAND_VOLUME in the middle of the headland
func _sea_nearness() -> float:
	if not coast:
		return 0.0
	var camera := get_viewport().get_camera_3d()
	if not camera:
		return 1.0
	# The CSG polygon is drawn in its local XY plane
	var local := coast.global_transform.affine_inverse() * camera.global_position
	var point := Vector2(local.x, local.y)
	var outline := coast.polygon
	if not Geometry2D.is_point_in_polygon(point, outline):
		return 1.0
	var distance := INF
	for i in outline.size():
		var edge := Geometry2D.get_closest_point_to_segment(point, outline[i], outline[(i + 1) % outline.size()])
		distance = minf(distance, point.distance_to(edge))
	return lerpf(1.0, INLAND_VOLUME, smoothstep(NEAR_SEA, FAR_SEA, distance))


## 1 beside a stream, LAKE_VOLUME beside a lake, 0 away from water or without a terrain
func _water_nearness() -> float:
	if not terrain:
		return 0.0
	var camera := get_viewport().get_camera_3d()
	if not camera:
		return 0.0
	var p := camera.global_position
	var near := 1.0 - smoothstep(NEAR_WATER, FAR_WATER, terrain.ground_at(p.x, p.z).b)
	var river := 1.0 if terrain.height_at(p.x, p.z) >= river_min_height else LAKE_VOLUME
	return near * river


func _on_lightning() -> void:
	# Thunder arrives after the flash, later for strikes further away
	await get_tree().create_timer(randf_range(0.3, 2.5)).timeout
	thunder.play()
