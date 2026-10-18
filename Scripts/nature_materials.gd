class_name NatureMaterials
extends Node

## Swaps the standard materials on trees, bushes, rocks and the lighthouse roofs for
## nature.gdshader at startup, so they collect snow and the trees and bushes sway in the wind.

@export var trees: Node3D
@export var rocks: Node3D
@export var roofs: Array[MeshInstance3D] = []
## Its scattered plants sway too, and its wind_strength (blended by WeatherManager) drives the trees
@export var vegetation: Node3D

const SHADER = preload("res://Materials/nature.gdshader")
const SNOW = preload("res://Assets/Textures/snow/snow_02_diff_2k.jpg")
## Lean per square meter of height at full wind: about 35 cm at the top of a 6 m tree
const TREE_SWAY = 0.01
const TREE_FLUTTER = 0.012
## Bushes are short, so they get more lean per meter: about 10 cm at 1.5 m
const BUSH_SWAY = 0.045
const BUSH_FLUTTER = 0.01

var converted := {}
var phase := 0.0
## Current wind, 0 calm to 1 gale, for scripts that need it (the flag cloth)
static var wind := 0.3


func _ready() -> void:
	for mesh in trees.find_children("*", "MeshInstance3D", true, false):
		_replace(mesh, TREE_SWAY, TREE_FLUTTER)
	for mesh in rocks.find_children("*", "MeshInstance3D", true, false):
		_replace(mesh, 0.0, 0.0)
	for mesh in roofs:
		_replace(mesh, 0.0, 0.0)
	# VegetationScatter places its plants two physics frames after it starts
	for i in 3:
		await get_tree().physics_frame
	for plants in vegetation.find_children("*", "MultiMeshInstance3D", true, false):
		# Grass and flower clumps have their own wind shader
		if plants.material_override or not plants.multimesh or not plants.multimesh.mesh:
			continue
		var mesh: Mesh = plants.multimesh.mesh
		for i in mesh.get_surface_count():
			mesh.surface_set_material(i, _convert(mesh.surface_get_material(i), BUSH_SWAY, BUSH_FLUTTER))


func _process(delta: float) -> void:
	wind = vegetation.wind_strength
	# One swing every 7 seconds in calm air, every 3.5 in a gale
	phase += delta * (0.9 + 0.9 * wind)
	RenderingServer.global_shader_parameter_set("tree_wind", wind)
	RenderingServer.global_shader_parameter_set("tree_wind_phase", phase)


func _replace(mesh: MeshInstance3D, sway: float, flutter: float) -> void:
	for i in mesh.get_surface_override_material_count():
		mesh.set_surface_override_material(i, _convert(mesh.get_active_material(i), sway, flutter))


## Shader version of a StandardMaterial3D, made once per material and reused
func _convert(source: Material, sway: float, flutter: float) -> Material:
	if not source is StandardMaterial3D or source.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA:
		return source
	var key := "%d %s" % [source.get_instance_id(), sway]
	if converted.has(key):
		return converted[key]
	var s: StandardMaterial3D = source
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("albedo", s.albedo_color)
	m.set_shader_parameter("albedo_texture", s.albedo_texture)
	m.set_shader_parameter("use_normal_map", s.normal_enabled and s.normal_texture != null)
	m.set_shader_parameter("normal_texture", s.normal_texture)
	m.set_shader_parameter("normal_scale", s.normal_scale)
	m.set_shader_parameter("roughness", s.roughness)
	m.set_shader_parameter("roughness_texture", s.roughness_texture)
	m.set_shader_parameter("roughness_channel", _channel(s.roughness_texture_channel))
	m.set_shader_parameter("metallic", s.metallic)
	m.set_shader_parameter("metallic_texture", s.metallic_texture)
	m.set_shader_parameter("metallic_channel", _channel(s.metallic_texture_channel))
	m.set_shader_parameter("use_ao", s.ao_enabled and s.ao_texture != null)
	m.set_shader_parameter("ao_texture", s.ao_texture)
	m.set_shader_parameter("ao_channel", _channel(s.ao_texture_channel))
	m.set_shader_parameter("ao_light_affect", s.ao_light_affect)
	if s.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
		m.set_shader_parameter("alpha_scissor", s.alpha_scissor_threshold)
	m.set_shader_parameter("uv1_scale", s.uv1_scale)
	m.set_shader_parameter("uv1_offset", s.uv1_offset)
	m.set_shader_parameter("snow_albedo", SNOW)
	m.set_shader_parameter("sway", sway)
	m.set_shader_parameter("flutter", flutter)
	converted[key] = m
	return m


func _channel(channel: BaseMaterial3D.TextureChannel) -> Vector4:
	if channel == BaseMaterial3D.TEXTURE_CHANNEL_GRAYSCALE:
		return Vector4(0.333, 0.333, 0.333, 0.0)
	var v := Vector4.ZERO
	v[channel] = 1.0
	return v
