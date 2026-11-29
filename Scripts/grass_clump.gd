@tool
class_name GrassClumpMesh
extends ArrayMesh

## A clump of grass blades built in code. Plain geometry with no textures or
## alpha cutout, so it's cheap to draw in large numbers. Materials/grass.gdshader
## bends it in the wind. UV.y runs from 0 at the root to 1 at the tip, and
## COLOR.r / COLOR.g hold a random value per blade for the shader to vary color.

## CURVED: the original blade, bent in the mesh and read by Materials/grass.gdshader.
## GODOT_HIGH / GODOT_LOW: GodotGrass's flat tapered blade (5 rows / a single triangle), drawn
## without any lean. Materials/spatial_veg_grass_blade.gdshader turns and bends each blade around
## its own root, which it finds in UV2.
enum Shape { CURVED, GODOT_HIGH, GODOT_LOW }

@export var blade_shape := Shape.CURVED:
	set(v):
		blade_shape = v
		rebuild()
@export var blades := 14:
	set(v):
		blades = v
		rebuild()
@export var segments := 4:
	set(v):
		segments = v
		rebuild()
@export var radius := 0.22:
	set(v):
		radius = v
		rebuild()
@export var min_height := 0.35:
	set(v):
		min_height = v
		rebuild()
@export var max_height := 0.75:
	set(v):
		max_height = v
		rebuild()
@export var min_width := 0.03:
	set(v):
		min_width = v
		rebuild()
@export var max_width := 0.05:
	set(v):
		max_width = v
		rebuild()
## How far a blade's tip leans out from its root, in meters
@export var max_lean := 0.18:
	set(v):
		max_lean = v
		rebuild()
@export var seed := 3:
	set(v):
		seed = v
		rebuild()
@export var material: Material:
	set(v):
		material = v
		rebuild()


func rebuild() -> void:
	clear_surfaces()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	for b in blades:
		if blade_shape == Shape.CURVED:
			add_blade(st, rng)
		else:
			add_flat_blade(st, rng)
	st.index()
	st.commit(self)
	if material:
		surface_set_material(0, material)
	# Wind bends blades past their rest shape, so keep them from being culled early. The
	# GodotGrass blades can lie flat, so they may reach as far as they are tall.
	custom_aabb = get_aabb().grow(maxf(0.4, max_height) if blade_shape != Shape.CURVED else 0.4)


func add_blade(st: SurfaceTool, rng: RandomNumberGenerator) -> void:
	var root := Vector2.RIGHT.rotated(rng.randf() * TAU) * radius * sqrt(rng.randf())
	var facing := rng.randf() * TAU
	var side := Vector3(cos(facing), 0.0, sin(facing))
	var lean_dir := Vector2.RIGHT.rotated(rng.randf() * TAU)
	var lean := rng.randf_range(0.2, 1.0) * max_lean
	var height := rng.randf_range(min_height, max_height)
	var width := rng.randf_range(min_width, max_width)
	var tint := Color(rng.randf(), rng.randf(), 0.0)

	var rows := []
	for i in segments + 1:
		var t := float(i) / segments
		var center := Vector3(root.x + lean_dir.x * lean * t * t, height * t, root.y + lean_dir.y * lean * t * t)
		var half := width * 0.5 * pow(1.0 - t, 0.7)
		# Blade surface normal, rolled outward at the edges so it shades as if rounded
		var up := Vector3(lean_dir.x * lean * 2.0 * t, height, lean_dir.y * lean * 2.0 * t).normalized()
		var n := side.cross(up).normalized()
		rows.append([center - side * half, center + side * half, (n - side * 0.6).normalized(), (n + side * 0.6).normalized(), t])

	for i in segments:
		var a: Array = rows[i]
		var b: Array = rows[i + 1]
		if i == segments - 1:
			vert(st, a[0], a[2], 0.0, a[4], tint)
			vert(st, a[1], a[3], 1.0, a[4], tint)
			vert(st, (b[0] + b[1]) * 0.5, (b[2] + b[3]).normalized(), 0.5, 1.0, tint)
		else:
			vert(st, a[0], a[2], 0.0, a[4], tint)
			vert(st, a[1], a[3], 1.0, a[4], tint)
			vert(st, b[0], b[2], 0.0, b[4], tint)
			vert(st, b[0], b[2], 0.0, b[4], tint)
			vert(st, a[1], a[3], 1.0, a[4], tint)
			vert(st, b[1], b[3], 1.0, b[4], tint)


## Half-width of a GodotGrass blade at each row, as a share of the base half-width (from
## assets/grass/grass_high.obj in github.com/2Retr0/GodotGrass, MIT), root to tip
const FLAT_PROFILE := [1.0, 0.95, 0.85, 0.6833, 0.4667, 0.0]


## A flat blade standing at a random spot in the clump, facing +Z, with UV2 holding where its
## root is so the shader can pivot it. The shader supplies all turn and bend.
func add_flat_blade(st: SurfaceTool, rng: RandomNumberGenerator) -> void:
	var root := Vector2.RIGHT.rotated(rng.randf() * TAU) * radius * sqrt(rng.randf())
	var height := rng.randf_range(min_height, max_height)
	var half_width := rng.randf_range(min_width, max_width) * 0.5
	var tint := Color(rng.randf(), rng.randf(), 0.0)
	var base := Vector3(root.x, 0.0, root.y)
	var normal := Vector3(0.0, 0.0, 1.0)
	if blade_shape == Shape.GODOT_LOW:
		vert(st, base + Vector3(-half_width, 0.0, 0.0), normal, 0.0, 0.0, tint, root)
		vert(st, base + Vector3(half_width, 0.0, 0.0), normal, 1.0, 0.0, tint, root)
		vert(st, base + Vector3(0.0, height, 0.0), normal, 0.5, 1.0, tint, root)
		return
	var rows := FLAT_PROFILE.size()
	for i in rows - 1:
		var t0 := float(i) / (rows - 1)
		var t1 := float(i + 1) / (rows - 1)
		var w0: float = half_width * FLAT_PROFILE[i]
		var w1: float = half_width * FLAT_PROFILE[i + 1]
		vert(st, base + Vector3(-w0, height * t0, 0.0), normal, 0.0, t0, tint, root)
		vert(st, base + Vector3(w0, height * t0, 0.0), normal, 1.0, t0, tint, root)
		if i == rows - 2:
			vert(st, base + Vector3(0.0, height * t1, 0.0), normal, 0.5, t1, tint, root)
		else:
			vert(st, base + Vector3(-w1, height * t1, 0.0), normal, 0.0, t1, tint, root)
			vert(st, base + Vector3(-w1, height * t1, 0.0), normal, 0.0, t1, tint, root)
			vert(st, base + Vector3(w0, height * t0, 0.0), normal, 1.0, t0, tint, root)
			vert(st, base + Vector3(w1, height * t1, 0.0), normal, 1.0, t1, tint, root)


func vert(st: SurfaceTool, pos: Vector3, normal: Vector3, u: float, v: float, tint: Color, root := Vector2.ZERO) -> void:
	st.set_normal(normal)
	st.set_uv(Vector2(u, v))
	st.set_uv2(root)
	st.set_color(tint)
	st.add_vertex(pos)
