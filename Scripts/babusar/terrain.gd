@tool
class_name BabusarTerrain
extends Node3D

## The real ground around Babusar Top, built from Assets/Babusar/Data by
## Assets/Babusar/tools/build_terrain.py.
##
## Four square height grids nest inside each other: near (2 m apart, the walkable area),
## mid (16 m, out to 8 km), far (128 m, out to 65 km) and horizon (1024 m, out to 524 km, so
## the ground reaches the horizon seen from the top). Each is drawn as 16 x 16 chunks
## of a flat grid mesh that babusar_terrain.gdshader lifts to the height in a float texture,
## at two levels of detail. Each outer grid skips the middle 2 x 2 chunks, where the finer
## grid sits. Only the near grid has collision.

const SHADER = preload("res://Materials/babusar_terrain.gdshader")
const CHUNKS = 16
const CELLS = 64
## Earth radius with typical refraction, for the drop of distant ground below the horizon
const EARTH_RADIUS = 7.4e6

## Distance to a chunk's center where it switches to its coarse mesh, per grid
@export var lod_distance := Vector4(260.0, 3500.0, 30000.0, 250000.0)
## Folder with the grids and meta.json written by a build_terrain.py
@export_dir var data_dir := "res://Assets/Babusar/Data/"
## Player can't walk farther than this from the pass, in meters along X or Z
@export var walk_limit := 990.0
## Ground textures and look, shared by all three grids. Each grid draws with its own copy.
@export var surface: ShaderMaterial
## Anisotropic filtering for the whole view. Higher keeps ground at a shallow angle from blurring
## into streaks, but costs frame time on every textured pixel.
@export var anisotropy := Viewport.ANISOTROPY_16X

var meta: Dictionary
var res := 1025
var near_heights: PackedFloat32Array
var near_spacing := 2.0
## Road, dirt and water distance on the near grid, in 0.1 m
var near_splat_a: PackedByteArray
## Snow, rock and grass density on the near grid, for placing plants and rocks
var near_splat_b: PackedByteArray
var materials: Array[ShaderMaterial] = []


func _ready() -> void:
	meta = JSON.parse_string(FileAccess.get_file_as_string(data_dir.path_join("meta.json")))
	res = int(meta.res)
	near_spacing = meta.near_spacing
	near_heights = _load("near_height", res * res * 4).to_float32_array()
	near_splat_a = _load("near_splat_a", res * res * 4)
	near_splat_b = _load("near_splat_b", res * res * 4)
	var splats := {
		"near_splat_a": _texture(near_splat_a, res, Image.FORMAT_RGBA8),
		"near_splat_b": _texture(near_splat_b, res, Image.FORMAT_RGBA8),
		"mid_splat": _texture(_load("mid_splat", res * res * 4), res, Image.FORMAT_RGBA8),
		"mid_road": _texture(_load("mid_road", int(meta.mid_road_res) ** 2), int(meta.mid_road_res), Image.FORMAT_R8),
		"far_splat": _texture(_load("far_splat", res * res * 2), res, Image.FORMAT_RG8),
		"horizon_splat": _texture(_load("horizon_splat", res * res * 2), res, Image.FORMAT_RG8),
	}
	var grids := [
		["near_height", near_spacing, near_heights],
		["mid_height", float(meta.mid_spacing), null],
		["far_height", float(meta.far_spacing), null],
		["horizon_height", float(meta.horizon_spacing), null],
	]
	var lod0 := _grid_mesh(CELLS)
	var lod1 := _grid_mesh(CELLS / 4)
	for ring in grids.size():
		var heights: PackedFloat32Array = grids[ring][2] if grids[ring][2] != null \
			else _load(grids[ring][0], res * res * 4).to_float32_array()
		var spacing: float = grids[ring][1]
		var mat: ShaderMaterial = surface.duplicate() if surface else ShaderMaterial.new()
		mat.shader = SHADER
		mat.set_shader_parameter("height_map", _texture(heights.to_byte_array(), res, Image.FORMAT_RF))
		mat.set_shader_parameter("height_spacing", spacing)
		mat.set_shader_parameter("height_res", res)
		mat.set_shader_parameter("skirt_depth", spacing * 3.0)
		mat.set_shader_parameter("near_spacing", near_spacing)
		mat.set_shader_parameter("mid_spacing", float(meta.mid_spacing))
		mat.set_shader_parameter("mid_road_spacing", float(meta.mid_road_spacing))
		mat.set_shader_parameter("far_spacing", float(meta.far_spacing))
		mat.set_shader_parameter("horizon_spacing", float(meta.horizon_spacing))
		mat.set_shader_parameter("ring", ring)
		for key in splats:
			mat.set_shader_parameter(key, splats[key])
		materials.append(mat)
		_build_ring(ring, heights, spacing, mat, lod0, lod1)
	if not Engine.is_editor_hint():
		_build_collision()
		# Most of this map is ground seen at a shallow angle, which blurs into streaks without
		# strong anisotropic filtering
		get_viewport().anisotropic_filtering_level = anisotropy


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if not camera:
		return
	if not Engine.is_editor_hint() and camera.far < 400000.0:
		camera.far = 450000.0
	for mat in materials:
		mat.set_shader_parameter("view_origin", camera.global_position)


## True where the near grid has data. Outside it, height_at, cover_at and ground_at repeat the edge.
func on_near_grid(x: float, z: float) -> bool:
	var half := near_spacing * (res - 1) * 0.5
	return absf(x) <= half and absf(z) <= half


## Ground height at a point on the near grid, bilinear like the shader
func height_at(x: float, z: float) -> float:
	var half := near_spacing * (res - 1) * 0.5
	var px := clampf((x + half) / near_spacing, 0.0, res - 1.001)
	var pz := clampf((z + half) / near_spacing, 0.0, res - 1.001)
	var ix := int(px)
	var iz := int(pz)
	var fx := px - ix
	var fz := pz - iz
	var i := iz * res + ix
	var a := lerpf(near_heights[i], near_heights[i + 1], fx)
	var b := lerpf(near_heights[i + res], near_heights[i + res + 1], fx)
	return lerpf(a, b, fz)


## Snow (r), rock (g), grass density (b) and bare shale ground (a) at a point on the near grid,
## 0 to 1, nearest cell
func cover_at(x: float, z: float) -> Color:
	var half := near_spacing * (res - 1) * 0.5
	var ix := clampi(roundi((x + half) / near_spacing), 0, res - 1)
	var iz := clampi(roundi((z + half) / near_spacing), 0, res - 1)
	var i := (iz * res + ix) * 4
	return Color(near_splat_b[i] / 255.0, near_splat_b[i + 1] / 255.0, near_splat_b[i + 2] / 255.0, near_splat_b[i + 3] / 255.0)


## Distance to the road (r), to dirt or gravel (g) and to water (b) at a point on the near
## grid, in meters up to 25.5, nearest cell
func ground_at(x: float, z: float) -> Color:
	var half := near_spacing * (res - 1) * 0.5
	var ix := clampi(roundi((x + half) / near_spacing), 0, res - 1)
	var iz := clampi(roundi((z + half) / near_spacing), 0, res - 1)
	var i := (iz * res + ix) * 4
	return Color(near_splat_a[i] * 0.1, near_splat_a[i + 1] * 0.1, near_splat_a[i + 2] * 0.1)


func _load(name: String, size: int) -> PackedByteArray:
	return FileAccess.get_file_as_bytes(data_dir.path_join(name + ".bin.zst")).decompress(size, FileAccess.COMPRESSION_ZSTD)


func _texture(data: PackedByteArray, size: int, format: Image.Format) -> ImageTexture:
	return ImageTexture.create_from_image(Image.create_from_data(size, size, false, format, data))


## A flat grid over 0..1 in X and Z with a skirt hanging from its edges, marked by UV2.x = 1,
## that the shader drops below the ground to hide gaps where neighbors differ in detail
func _grid_mesh(cells: int) -> ArrayMesh:
	var verts := PackedVector3Array()
	var uv2 := PackedVector2Array()
	var indices := PackedInt32Array()
	var n := cells + 1
	for z in n:
		for x in n:
			verts.append(Vector3(float(x) / cells, 0.0, float(z) / cells))
			uv2.append(Vector2.ZERO)
	for z in cells:
		for x in cells:
			var i := z * n + x
			indices.append_array([i, i + 1, i + n, i + 1, i + n + 1, i + n])
	# Skirt: walk the border once, with a dropped copy of each edge vertex
	var border: Array[int] = []
	for x in n:
		border.append(x)
	for z in range(1, n):
		border.append(z * n + cells)
	for x in range(cells - 1, -1, -1):
		border.append(cells * n + x)
	for z in range(cells - 1, -1, -1):
		border.append(z * n)
	var first := verts.size()
	for b in border:
		verts.append(verts[b])
		uv2.append(Vector2(1.0, 0.0))
	for k in border.size() - 1:
		var a := border[k]
		var b := border[k + 1]
		var da := first + k
		var db := first + k + 1
		# Faces both ways, so the skirt shows from either side
		indices.append_array([a, b, da, b, db, da, a, da, b, b, da, db])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV2] = uv2
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _build_ring(ring: int, heights: PackedFloat32Array, spacing: float, mat: ShaderMaterial, lod0: ArrayMesh, lod1: ArrayMesh) -> void:
	var chunk := spacing * CELLS
	var half := chunk * CHUNKS * 0.5
	var node := Node3D.new()
	node.name = ["Near", "Mid", "Far", "Horizon"][ring]
	add_child(node)
	for cz in CHUNKS:
		for cx in CHUNKS:
			if ring > 0 and cx in [7, 8] and cz in [7, 8]:
				continue
			# Height range of the chunk, for culling. Distant ground sinks below the horizon,
			# so far chunks reach lower.
			var lo := INF
			var hi := -INF
			for z in range(cz * CELLS, (cz + 1) * CELLS + 1, 4):
				for x in range(cx * CELLS, (cx + 1) * CELLS + 1, 4):
					var h := heights[z * res + x]
					lo = minf(lo, h)
					hi = maxf(hi, h)
			var drop := (Vector2(cx - 7.5, cz - 7.5).length() + 1.0) * chunk
			drop = drop * drop / (2.0 * EARTH_RADIUS)
			var aabb := AABB(Vector3(0, lo - spacing * 4.0 - drop - 5.0, 0), Vector3(1, hi - lo + spacing * 8.0 + drop + 10.0, 1))
			var center := Vector3(-half + (cx + 0.5) * chunk, 0, -half + (cz + 0.5) * chunk)
			for lod in 2:
				var mi := MeshInstance3D.new()
				mi.name = "C%d_%d_%d" % [cx, cz, lod]
				mi.mesh = lod0 if lod == 0 else lod1
				mi.material_override = mat
				mi.custom_aabb = aabb
				mi.position = Vector3(-half + cx * chunk, 0, -half + cz * chunk)
				mi.scale = Vector3(chunk, 1, chunk)
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if ring == 0 \
					else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				if lod == 0:
					mi.visibility_range_end = lod_distance[ring]
				else:
					mi.visibility_range_begin = lod_distance[ring]
				node.add_child(mi)


func _build_collision() -> void:
	var body := StaticBody3D.new()
	body.name = "Collision"
	var shape := HeightMapShape3D.new()
	shape.map_width = res
	shape.map_depth = res
	shape.map_data = near_heights
	var col := CollisionShape3D.new()
	col.shape = shape
	col.scale = Vector3(near_spacing, 1.0, near_spacing)
	body.add_child(col)
	# Walls at the edge of the walkable area
	for side in 4:
		var wall := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(walk_limit * 2.0, 2000.0, 2.0) if side < 2 else Vector3(2.0, 2000.0, walk_limit * 2.0)
		wall.shape = box
		var s := 1.0 if side % 2 == 0 else -1.0
		wall.position = Vector3(0, 0, s * (walk_limit + 1.0)) if side < 2 else Vector3(s * (walk_limit + 1.0), 0, 0)
		body.add_child(wall)
	add_child(body)
