extends Node3D

## Street lamps and lanterns placed under this node. They fade on at dusk and off at dawn,
## and stay on during storms. Each light keeps the energy set in its scene as its full brightness,
## and the bulb and glass materials glow along with it.

@export var sky: Sky3D
@export var weather: WeatherManager
## Glowing materials outside GLOW. They fade with the lamps up to the energy saved in them.
@export var emissives: Array[StandardMaterial3D] = []
## Shown only while the lamps are on, such as lit window panels
@export var night_only: Array[Node3D] = []

## Hours the lamps switch on and off
const ON_HOUR = 19.0
const OFF_HOUR = 6.5
## Seconds to fade fully on or off
const FADE = 1.5
## Materials that glow when lit, and how bright
const GLOW = {"street_lamp_01_bulb": 6.0, "street_lamp_01_glass": 0.6, "Lantern_01_glass": 1.5}
const GLOW_COLOR = Color(1.0, 0.75, 0.45)

var lights: Array[Light3D] = []
var full_energy: Array[float] = []
var full_emission: Array[float] = []
## Glowing copy of each material in GLOW, shared by every lamp
var glow_materials := {}
## 0 = off, 1 = fully on
var level := 0.0


func _ready() -> void:
	for light in find_children("*", "Light3D", true, false):
		lights.append(light)
		full_energy.append(light.light_energy)
	for material in emissives:
		full_emission.append(material.emission_energy_multiplier)
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		for surface in mesh.mesh.get_surface_count():
			var material := mesh.get_active_material(surface)
			if material is StandardMaterial3D and GLOW.has(material.resource_name):
				mesh.set_surface_override_material(surface, _glow_material(material))
	_apply()


func _glow_material(material: StandardMaterial3D) -> StandardMaterial3D:
	if not glow_materials.has(material):
		var glow: StandardMaterial3D = material.duplicate()
		glow.emission_enabled = true
		glow.emission = GLOW_COLOR
		glow_materials[material] = glow
	return glow_materials[material]


func _process(delta: float) -> void:
	var hour := sky.current_time
	var on := hour >= ON_HOUR or hour < OFF_HOUR or weather.current == "storm"
	var target := 1.0 if on else 0.0
	if level != target:
		level = move_toward(level, target, delta / FADE)
		_apply()


func _apply() -> void:
	for i in lights.size():
		lights[i].light_energy = full_energy[i] * level
		lights[i].visible = level > 0.0
	for material in glow_materials:
		glow_materials[material].emission_energy_multiplier = GLOW[material.resource_name] * level
	for i in emissives.size():
		emissives[i].emission_energy_multiplier = full_emission[i] * level
	for node in night_only:
		node.visible = level > 0.0
