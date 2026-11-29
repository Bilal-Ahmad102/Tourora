class_name BabusarRocks
extends Node3D

## Stones and rock slabs over the walkable area of Babusar Top, thickest where the terrain's
## rock mask is high and scattered thinly through the meadows. One lumpy rock mesh, made here
## from a noise-displaced sphere, is stretched, squashed and tilted differently for each copy.
## Rocks are grouped in 128 m chunks, with a lighter mesh past lod_distance. On the bare top of
## the pass, flat shale slabs lie everywhere; they are small, so only drawn close to the camera.

@export var terrain: BabusarTerrain
@export var material: Material
## Grey shale for the flat slabs
@export var slab_material: Material
## Scanned rocks to scatter, shaded with material; without them a noisy sphere is used
@export var rock_models: Array[PackedScene] = []
## Rocks per square meter on fully rocky ground, and on open meadow
@export var rock_density := 0.012
@export var meadow_density := 0.0015
@export var lod_distance := 180.0
@export var visible_distance := 700.0
@export var seed := 7
## Shale slabs per square meter on fully bare ground, and how far they are drawn
@export var slab_density := 0.2
@export var slab_distance := 70.0

const CHUNK = 128.0


func _ready() -> void:
	if not terrain or not terrain.near_heights.size():
		await get_tree().process_frame
	# Each shape as [near mesh, far mesh, transform that fits it in a 1 m box sitting on its middle]
	var shapes := []
	for scene in rock_models:
		var part: Array = ModelParts.load_parts(scene, 300)[0]
		var box: AABB = part[1] * part[0].get_aabb()
		var fit := 1.0 / maxf(box.size.x, maxf(box.size.y, box.size.z))
		var to_unit: Transform3D = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * fit), -box.get_center() * fit) * part[1]
		shapes.append([part[0], ModelParts.simplify(part[0], 50), to_unit])
	if shapes.is_empty():
		shapes.append([_rock_mesh(2), _rock_mesh(1), Transform3D.IDENTITY])
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var half := terrain.near_spacing * (terrain.res - 1) * 0.5
	var count := int(half * 2.0 / CHUNK)
	var total := 0
	for cz in count:
		for cx in count:
			var origin := Vector2(-half + cx * CHUNK, -half + cz * CHUNK)
			var transforms := []
			for k in shapes.size():
				transforms.append([])
			for i in int(CHUNK * CHUNK * rock_density):
				var p := origin + Vector2(rng.randf(), rng.randf()) * CHUNK
				var cover := terrain.cover_at(p.x, p.y)
				var ground := terrain.ground_at(p.x, p.y)
				var chance := lerpf(meadow_density / rock_density, 1.0, cover.g) * (1.0 - cover.r)
				if rng.randf() > chance or ground.r < 6.0 or ground.g < 1.5 or ground.b < 1.0:
					continue
				var k := rng.randi() % shapes.size()
				transforms[k].append(_place(p, cover.g, rng) * shapes[k][2])
			var center := Vector3(origin.x + CHUNK * 0.5, 0.0, origin.y + CHUNK * 0.5)
			for k in shapes.size():
				total += transforms[k].size()
				if not transforms[k].is_empty():
					_chunk(shapes[k], transforms[k], center)
	print_verbose("Babusar rocks: ", total)
	_slabs(shapes[0][1], shapes[0][2], half)


## The rocks of one shape in one chunk: full detail near, the light mesh farther out
func _chunk(shape: Array, transforms: Array, center: Vector3) -> void:
	for lod in 2:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = shape[0] if lod == 0 else shape[1]
		mm.instance_count = transforms.size()
		for i in transforms.size():
			var t: Transform3D = transforms[i]
			mm.set_instance_transform(i, Transform3D(t.basis, t.origin - center))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = material
		mi.position = center
		if lod == 0:
			mi.visibility_range_end = lod_distance
		else:
			mi.visibility_range_begin = lod_distance
			mi.visibility_range_end = visible_distance
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


## Flat broken shale on the bare ground, in 32 m chunks so little is drawn past slab_distance
func _slabs(mesh: Mesh, to_unit: Transform3D, half: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed + 1
	var size := 32.0
	var count := int(half * 2.0 / size)
	for cz in count:
		for cx in count:
			var origin := Vector2(-half + cx * size, -half + cz * size)
			var center := Vector3(origin.x + size * 0.5, 0.0, origin.y + size * 0.5)
			if terrain.cover_at(center.x, center.z).a < 0.05 and terrain.cover_at(origin.x, origin.y).a < 0.05:
				continue
			var transforms: Array[Transform3D] = []
			for i in int(size * size * slab_density):
				var p := origin + Vector2(rng.randf(), rng.randf()) * size
				var cover := terrain.cover_at(p.x, p.y)
				var ground := terrain.ground_at(p.x, p.y)
				if rng.randf() > cover.a or ground.r < 5.0 or ground.g < 1.0:
					continue
				var s := 0.2 + pow(rng.randf(), 2.0) * 1.0
				var t := _place(p, 0.0, rng)
				var scale := Vector3(rng.randf_range(0.8, 1.6), rng.randf_range(0.12, 0.25), rng.randf_range(0.8, 1.6)) * s
				var basis := Basis(t.basis.get_rotation_quaternion()).scaled_local(scale)
				transforms.append(Transform3D(basis, Vector3(p.x, terrain.height_at(p.x, p.y) - scale.y * 0.1, p.y) - center) * to_unit)
			if transforms.is_empty():
				continue
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = mesh
			mm.instance_count = transforms.size()
			for i in transforms.size():
				mm.set_instance_transform(i, transforms[i])
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			mi.material_override = slab_material if slab_material else material
			mi.position = center
			mi.visibility_range_end = slab_distance
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)


## A rock at p: mostly small stones, now and then a big slab, larger and flatter on rocky ground,
## tilted to the slope and sunk partly into it
func _place(p: Vector2, rockiness: float, rng: RandomNumberGenerator) -> Transform3D:
	var size := 0.25 + pow(rng.randf(), 3.0) * lerpf(1.2, 3.5, rockiness)
	var flat := rng.randf_range(0.35, 0.8)
	var scale := Vector3(rng.randf_range(0.7, 1.4), flat, rng.randf_range(0.7, 1.4)) * size
	var y := terrain.height_at(p.x, p.y)
	var gx := terrain.height_at(p.x + 1.0, p.y) - terrain.height_at(p.x - 1.0, p.y)
	var gz := terrain.height_at(p.x, p.y + 1.0) - terrain.height_at(p.x, p.y - 1.0)
	var up := Vector3(-gx, 2.0, -gz).normalized().slerp(Vector3.UP, 0.3)
	var basis := Basis(Vector3.UP, rng.randf() * TAU)
	basis = Basis(Vector3.UP.cross(up).normalized(), Vector3.UP.angle_to(up)) * basis if up.dot(Vector3.UP) < 0.999 else basis
	basis = basis.rotated(basis.x, rng.randf_range(-0.25, 0.25))
	return Transform3D(basis.scaled_local(scale), Vector3(p.x, y - scale.y * 0.35, p.y))


## A unit lump: an icosphere subdivided `levels` times, pushed in and out by noise
func _rock_mesh(levels: int) -> ArrayMesh:
	var t := (1.0 + sqrt(5.0)) / 2.0
	var verts: Array[Vector3] = []
	for v in [Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0),
			Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t),
			Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]:
		verts.append(v.normalized())
	var faces := [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4],
		[11, 10, 2], [10, 7, 6], [7, 1, 8], [3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9],
		[4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]]
	for l in levels:
		var mids := {}
		var next := []
		for f in faces:
			var m := []
			for e in 3:
				var a: int = f[e]
				var b: int = f[(e + 1) % 3]
				var key := Vector2i(mini(a, b), maxi(a, b))
				if not mids.has(key):
					mids[key] = verts.size()
					verts.append(((verts[a] + verts[b]) * 0.5).normalized())
				m.append(mids[key])
			next.append_array([[f[0], m[0], m[2]], [f[1], m[1], m[0]], [f[2], m[2], m[1]], [m[0], m[1], m[2]]])
		faces = next
	var noise := FastNoiseLite.new()
	noise.seed = seed
	noise.frequency = 1.1
	noise.fractal_octaves = 3
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for f in faces:
		for i in [0, 2, 1]:
			var v: Vector3 = verts[f[i]]
			var bump := noise.get_noise_3dv(v * 1.6) * 0.35
			# Flatten the underside so rocks sit on the ground instead of balancing
			var p := v * (1.0 + bump)
			p.y = maxf(p.y, -0.35)
			st.add_vertex(p * 0.5)
	st.generate_normals()
	return st.commit()
