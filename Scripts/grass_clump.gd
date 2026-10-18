@tool
class_name GrassClumpMesh
extends ArrayMesh

## A clump of grass blades built in code. Plain geometry with no textures or
## alpha cutout, so it's cheap to draw in large numbers. Materials/grass.gdshader
## bends it in the wind. UV.y runs from 0 at the root to 1 at the tip, and
## COLOR.r / COLOR.g hold a random value per blade for the shader to vary color.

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
		add_blade(st, rng)
	st.index()
	st.commit(self)
	if material:
		surface_set_material(0, material)
	# Wind bends blades past their rest shape, so keep them from being culled early
	custom_aabb = get_aabb().grow(0.4)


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


func vert(st: SurfaceTool, pos: Vector3, normal: Vector3, u: float, v: float, tint: Color) -> void:
	st.set_normal(normal)
	st.set_uv(Vector2(u, v))
	st.set_color(tint)
	st.add_vertex(pos)
