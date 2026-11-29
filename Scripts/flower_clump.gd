@tool
class_name FlowerClumpMesh
extends ArrayMesh

## A few tall stems with flower heads, built in code to stand just above the grass.
## Uses Materials/grass.gdshader so it sways with the same wind: UV.y runs 0 at the
## root to 1 at the head, and COLOR.b marks the part (0 stem, 0.5 flower center,
## 1 petal). Petal and center colors come from the material.

enum Shape { DAISY, POPPY, SPIKE }

## DAISY: flat ring of thin petals. POPPY: four broad petals cupped upward, like a
## California poppy. SPIKE: small florets crowded up the top of the stem, like lupine.
@export var shape := Shape.DAISY:
	set(v):
		shape = v
		rebuild()

@export var stems := 3:
	set(v):
		stems = v
		rebuild()
@export var radius := 0.15:
	set(v):
		radius = v
		rebuild()
@export var min_height := 0.8:
	set(v):
		min_height = v
		rebuild()
@export var max_height := 1.2:
	set(v):
		max_height = v
		rebuild()
@export var petals := 7:
	set(v):
		petals = v
		rebuild()
## Flower head radius in meters
@export var head_size := 0.035:
	set(v):
		head_size = v
		rebuild()
@export var seed := 5:
	set(v):
		seed = v
		rebuild()
@export var material: Material:
	set(v):
		material = v
		rebuild()

const STEM_WIDTH = 0.006
const STEM_SEGMENTS = 3


func rebuild() -> void:
	clear_surfaces()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	for s in stems:
		add_flower(st, rng)
	st.index()
	st.commit(self)
	if material:
		surface_set_material(0, material)
	custom_aabb = get_aabb().grow(0.4)


func add_flower(st: SurfaceTool, rng: RandomNumberGenerator) -> void:
	var root := Vector2.RIGHT.rotated(rng.randf() * TAU) * radius * sqrt(rng.randf())
	var height := rng.randf_range(min_height, max_height)
	var lean := Vector2.RIGHT.rotated(rng.randf() * TAU) * rng.randf_range(0.02, 0.12)
	var side := Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU)
	var tint := Color(rng.randf(), rng.randf(), 0.0)

	# Stem: a thin strip that curves toward its lean
	var points := []
	for i in STEM_SEGMENTS + 1:
		var t := float(i) / STEM_SEGMENTS
		points.append(Vector3(root.x + lean.x * t * t, height * t, root.y + lean.y * t * t))
	var n := side.cross(Vector3.UP).normalized()
	for i in STEM_SEGMENTS:
		var a: Vector3 = points[i]
		var b: Vector3 = points[i + 1]
		var ta := float(i) / STEM_SEGMENTS
		var tb := float(i + 1) / STEM_SEGMENTS
		var w := side * STEM_WIDTH * 0.5
		quad(st, a - w, a + w, b - w, b + w, n, ta, tb, tint)

	var top: Vector3 = points[STEM_SEGMENTS]
	var center := Color(tint.r, tint.g, 0.5)
	var petal := Color(tint.r, tint.g, 1.0)
	match shape:
		Shape.DAISY:
			add_daisy(st, rng, top, side, petal, center)
		Shape.POPPY:
			add_poppy(st, rng, top, side, petal, center)
		Shape.SPIKE:
			add_spike(st, rng, points, height, petal)


## A ring of petals around a small center, facing up and a little to one side
func add_daisy(st: SurfaceTool, rng: RandomNumberGenerator, top: Vector3, side: Vector3, petal: Color, center: Color) -> void:
	var facing := Basis(side, rng.randf_range(0.1, 0.5))
	var up := facing * Vector3.UP
	var spin := rng.randf() * TAU
	for p in petals:
		var a0 := spin + TAU * p / petals
		var dir := facing * Vector3(cos(a0), 0.0, sin(a0))
		var across := facing * Vector3(-sin(a0), 0.0, cos(a0))
		var inner := top + dir * head_size * 0.25
		var outer := top + dir * head_size + up * head_size * 0.15
		var w := across * head_size * 0.22
		quad(st, inner - w * 0.5, inner + w * 0.5, outer - w, outer + w, up, 1.0, 1.0, petal)
	add_center(st, top, facing, up, head_size * 0.3, center)


## Four broad petals that cup upward, two segments each so the cup curves
func add_poppy(st: SurfaceTool, rng: RandomNumberGenerator, top: Vector3, side: Vector3, petal: Color, center: Color) -> void:
	var facing := Basis(side, rng.randf_range(0.0, 0.35))
	var up := facing * Vector3.UP
	var spin := rng.randf() * TAU
	for p in 4:
		var a0 := spin + TAU * p / 4.0
		var dir := facing * Vector3(cos(a0), 0.0, sin(a0))
		var across := facing * Vector3(-sin(a0), 0.0, cos(a0))
		var mid := top + dir * head_size * 0.55 + up * head_size * 0.35
		var outer := top + dir * head_size * 0.9 + up * head_size * 0.95
		var w0 := across * head_size * 0.15
		var w1 := across * head_size * 0.55
		var w2 := across * head_size * 0.5
		quad(st, top - w0, top + w0, mid - w1, mid + w1, up, 1.0, 1.0, petal)
		quad(st, mid - w1, mid + w1, outer - w2, outer + w2, up, 1.0, 1.0, petal)
	add_center(st, top + up * 0.003, facing, up, head_size * 0.18, center)


## Small pea-like florets packed around the top of the stem in a narrowing cone,
## like lupine. Each floret is a little diamond facing out and slightly up.
func add_spike(st: SurfaceTool, rng: RandomNumberGenerator, points: Array, height: float, petal: Color) -> void:
	var florets := petals * 6
	var top: Vector3 = points[STEM_SEGMENTS]
	var below: Vector3 = points[STEM_SEGMENTS - 1]
	var spike_top := top + Vector3(0, height * 0.1, 0)
	for f in florets:
		var t := float(f) / florets
		var on_stem := below.lerp(spike_top, 0.15 + 0.85 * t)
		var a0 := f * 2.4 + rng.randf() * 0.5
		var out := Vector3(cos(a0), 0.25, sin(a0)).normalized()
		var reach := head_size * 0.22 * (1.0 - 0.7 * t)
		var size := head_size * 0.16 * (1.0 - 0.5 * t)
		var center := on_stem + out * reach
		var right := out.cross(Vector3.UP).normalized() * size
		var up := Vector3.UP * size * 1.2
		# A diamond: two triangles around the floret's center
		vert(st, center - right, out, 1.0, petal)
		vert(st, center + up, out, 1.0, petal)
		vert(st, center + right, out, 1.0, petal)
		vert(st, center - right, out, 1.0, petal)
		vert(st, center + right, out, 1.0, petal)
		vert(st, center - up * 0.6, out, 1.0, petal)


func add_center(st: SurfaceTool, top: Vector3, facing: Basis, up: Vector3, size: float, center: Color) -> void:
	var c := 6
	for i in c:
		var a1 := TAU * i / c
		var a2 := TAU * (i + 1) / c
		vert(st, top + up * 0.004, up, 1.0, center)
		vert(st, top + facing * Vector3(cos(a1), 0.0, sin(a1)) * size, up, 1.0, center)
		vert(st, top + facing * Vector3(cos(a2), 0.0, sin(a2)) * size, up, 1.0, center)


func quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, ta: float, tb: float, color: Color) -> void:
	vert(st, a, n, ta, color)
	vert(st, b, n, ta, color)
	vert(st, c, n, tb, color)
	vert(st, c, n, tb, color)
	vert(st, b, n, ta, color)
	vert(st, d, n, tb, color)


func vert(st: SurfaceTool, pos: Vector3, normal: Vector3, v: float, color: Color) -> void:
	st.set_normal(normal)
	st.set_uv(Vector2(0.5, v))
	st.set_color(color)
	st.add_vertex(pos)
