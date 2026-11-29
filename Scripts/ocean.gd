extends "res://Assets/Ocean/water/water.gd"

## The FFT ocean from GodotOceanWaves, fitted to this scene. The wave mesh follows the camera,
## a flat ring of the same water carries the sea out to the horizon, and the waves grow and
## calm with the weather's wind (their direction is set on the cascades to match it).

## Flat water reaches this far from the camera, in meters
const HORIZON = 3000.0
## The wave mesh reaches 256 m from its center; the ring starts a little inside so no gap shows
const RING_INNER = 250.0
## Wave height multiplier in calm air (wind 0) and in a gale (wind 1)
const CALM_SCALE = 0.35
const GALE_SCALE = 1.4
## Foam multiplier in calm air and in a gale, so whitecaps only break up the sea in rough weather
const CALM_FOAM = 0.15
const GALE_FOAM = 1.0

## Each cascade's displacement and normal scale as set in the scene, before the weather scales them
var base_scales: Array[Vector2] = []
var base_foam: Array[float] = []
var weather_scale := -1.0


func _ready() -> void:
	super()
	if Engine.is_editor_hint():
		return
	for p in parameters:
		base_scales.append(Vector2(p.displacement_scale, p.normal_scale))
		base_foam.append(p.foam_amount)
	_add_horizon_ring()


func _process(delta: float) -> void:
	super(delta)
	if Engine.is_editor_hint():
		return
	# Move in whole meters, the size of the finest mesh cell, so the waves don't swim
	var camera := get_viewport().get_camera_3d()
	if camera:
		global_position = Vector3(roundf(camera.global_position.x), global_position.y, roundf(camera.global_position.z))
	var wind: float = NatureMaterials.wind
	var s := lerpf(CALM_SCALE, GALE_SCALE, wind)
	if absf(s - weather_scale) > 0.005:
		weather_scale = s
		for i in parameters.size():
			parameters[i].displacement_scale = base_scales[i].x * s
			parameters[i].normal_scale = base_scales[i].y * lerpf(1.0, s, 0.5)
			parameters[i].foam_amount = base_foam[i] * lerpf(CALM_FOAM, GALE_FOAM, wind)


## Four flat strips around the wave mesh, out to HORIZON, using the same water material
func _add_horizon_ring() -> void:
	var a := RING_INNER
	var b := HORIZON
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	for r in [Rect2(-b, -b, 2 * b, b - a), Rect2(-b, a, 2 * b, b - a), Rect2(-b, -a, b - a, 2 * a), Rect2(a, -a, b - a, 2 * a)]:
		var corners := [Vector3(r.position.x, 0, r.position.y), Vector3(r.end.x, 0, r.position.y),
			Vector3(r.end.x, 0, r.end.y), Vector3(r.position.x, 0, r.end.y)]
		for i in [0, 1, 2, 0, 2, 3]:
			st.add_vertex(corners[i])
	var ring := MeshInstance3D.new()
	ring.name = "HorizonRing"
	ring.mesh = st.commit()
	ring.material_override = material_override  # the ocean's, or the lake's on Deosai
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)
