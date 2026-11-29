extends MeshInstance3D

## Cloth simulation for the flag: a grid of points joined by stretch, shear and bend links,
## pinned along the pole edge. Gravity pulls it down and the wind pushes on each bit of cloth
## according to how squarely it faces the wind, which is what makes a real flag flap.
## The node sits at the top of the pole; the cloth hangs from here along local Y.

@export var texture: Texture2D
@export var size := Vector2(2.4, 1.263)
## Points across and down the cloth
@export var columns := 17
@export var rows := 9

## Same downwind direction as the grass, trees and clouds
const WIND_DIR = Vector3(0.944, 0.0, 0.330)
const GRAVITY = Vector3(0, -9.8, 0)
## How hard the wind pushes on cloth facing it, per m/s of wind
const DRAG = 2.2
## Wind speed in m/s at NatureMaterials.wind 0 and 1
const CALM_SPEED = 1.5
const GALE_SPEED = 16.0
## Velocity kept each step; lower settles faster
const DAMPING = 0.995
const STEP = 1.0 / 90.0
const ITERATIONS = 4
## Keeps the cloth from passing through the pole
const POLE_RADIUS = 0.07
## Stop simulating past this distance from the camera
const SIM_DISTANCE = 80.0

var pos := PackedVector3Array()
var prev := PackedVector3Array()
var pinned := PackedByteArray()
var links := PackedInt32Array()
var rest := PackedFloat32Array()
var stiffness := PackedFloat32Array()
var uvs := PackedVector2Array()
var indices := PackedInt32Array()
var array_mesh := ArrayMesh.new()
var material := StandardMaterial3D.new()
var time := 0.0
var leftover := 0.0


func _ready() -> void:
	var dx := size.x / (columns - 1)
	var dy := size.y / (rows - 1)
	# Start hanging straight out downwind
	var out := global_basis.inverse() * WIND_DIR
	out.y = 0.0
	out = out.normalized() if out.length() > 0.01 else Vector3.RIGHT
	for r in rows:
		for c in columns:
			var p := out * c * dx + Vector3(0, -r * dy, 0)
			pos.append(p)
			prev.append(p)
			pinned.append(1 if c == 0 else 0)
			uvs.append(Vector2(float(c) / (columns - 1), float(r) / (rows - 1)))
	for r in rows:
		for c in columns:
			# Stretch, shear and bend links; bend links skip a point and are softer
			if c + 1 < columns: _link(r, c, r, c + 1, 1.0)
			if r + 1 < rows: _link(r, c, r + 1, c, 1.0)
			if c + 1 < columns and r + 1 < rows:
				_link(r, c, r + 1, c + 1, 0.6)
				_link(r, c + 1, r + 1, c, 0.6)
			if c + 2 < columns: _link(r, c, r, c + 2, 0.3)
			if r + 2 < rows: _link(r, c, r + 2, c, 0.3)
			if c + 1 < columns and r + 1 < rows:
				var i := r * columns + c
				indices.append_array([i, i + 1, i + columns, i + 1, i + columns + 1, i + columns])

	material.albedo_texture = texture
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.roughness = 0.85
	material.backlight_enabled = true
	material.backlight = Color(0.3, 0.3, 0.3)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mesh = array_mesh
	_update_mesh()


func _link(r1: int, c1: int, r2: int, c2: int, k: float) -> void:
	var a := r1 * columns + c1
	var b := r2 * columns + c2
	links.append_array([a, b])
	rest.append((pos[a] - pos[b]).length())
	stiffness.append(k)


func _process(delta: float) -> void:
	# Only simulate while the flag is close enough and on screen
	var camera := get_viewport().get_camera_3d()
	if camera and (camera.global_position.distance_to(global_position) > SIM_DISTANCE
			or not camera.is_position_in_frustum(to_global(pos[pos.size() / 2]))):
		return
	# Fixed steps keep the cloth stable whatever the frame rate; never more than 4 per frame
	leftover = minf(leftover + delta, STEP * 4.0)
	while leftover >= STEP:
		leftover -= STEP
		_step()
	_update_mesh()


func _step() -> void:
	time += STEP
	var strength: float = NatureMaterials.wind
	var to_local := global_basis.inverse()
	var down := to_local * GRAVITY
	# Gusts swell and fade, and the wind swings side to side and up and down a little
	var speed := lerpf(CALM_SPEED, GALE_SPEED, strength) * (1.0 + 0.25 * sin(time * 0.9) + 0.15 * sin(time * 2.3 + 1.0))
	var side := WIND_DIR.cross(Vector3.UP)
	var wind := to_local * (WIND_DIR * speed + side * speed * 0.2 * sin(time * 1.7) + Vector3.UP * speed * 0.1 * sin(time * 1.1 + 2.0))
	var normals := _normals()

	for i in pos.size():
		if pinned[i]:
			continue
		var p := pos[i]
		var velocity := (p - prev[i]) / STEP
		var n := normals[i]
		# Each point of cloth gets a slightly different puff, so ripples run along it
		var puff := 1.0 + 0.2 * sin(time * 6.0 - p.length() * 3.0)
		var push := n * n.dot(wind * puff - velocity) * DRAG
		prev[i] = p
		pos[i] = p + velocity * STEP * DAMPING + (down + push) * STEP * STEP

	for _n in ITERATIONS:
		for k in rest.size():
			var a := links[k * 2]
			var b := links[k * 2 + 1]
			var d := pos[b] - pos[a]
			var length := d.length()
			if length < 0.00001:
				continue
			var fix := d * ((length - rest[k]) / length) * stiffness[k]
			if pinned[a]:
				pos[b] -= fix
			elif pinned[b]:
				pos[a] += fix
			else:
				pos[a] += fix * 0.5
				pos[b] -= fix * 0.5

	for i in pos.size():
		var flat := Vector2(pos[i].x, pos[i].z)
		if not pinned[i] and flat.length() < POLE_RADIUS:
			flat = flat.normalized() * POLE_RADIUS if flat.length() > 0.0001 else Vector2(POLE_RADIUS, 0)
			pos[i] = Vector3(flat.x, pos[i].y, flat.y)


func _normals() -> PackedVector3Array:
	var normals := PackedVector3Array()
	normals.resize(pos.size())
	for r in rows:
		for c in columns:
			var i := r * columns + c
			var across := pos[r * columns + mini(c + 1, columns - 1)] - pos[r * columns + maxi(c - 1, 0)]
			var along := pos[mini(r + 1, rows - 1) * columns + c] - pos[maxi(r - 1, 0) * columns + c]
			normals[i] = along.cross(across).normalized()
	return normals


func _update_mesh() -> void:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = pos
	arrays[Mesh.ARRAY_NORMAL] = _normals()
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	array_mesh.clear_surfaces()
	array_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	array_mesh.surface_set_material(0, material)
