class_name ModelParts

## Loads the meshes of a scanned model with their transforms, cut down to a triangle budget so
## hundreds of copies stay cheap, and scatters copies as MultiMeshes in cells that each stop
## drawing past a set distance.


## [mesh, transform, name] for each mesh in the model, or only the named ones, each simplified
## to at most max_tris triangles
static func load_parts(scene: PackedScene, max_tris: int, only: Array = []) -> Array:
	var root: Node3D = scene.instantiate()
	var parts := []
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if not only.is_empty() and not only.has(String(mi.name)):
			continue
		var t := Transform3D.IDENTITY
		var node: Node = mi
		while node != root:
			t = node.transform * t
			node = node.get_parent()
		parts.append([simplify(mi.mesh, max_tris), t, String(mi.name)])
	root.free()
	return parts


## The coarsest of the mesh's generated detail levels that still has max_tris triangles or more,
## as a plain mesh with the original materials
static func simplify(mesh: Mesh, max_tris: int) -> ArrayMesh:
	var total := 0
	for s in mesh.get_surface_count():
		total += mesh.surface_get_array_index_len(s) / 3
	if total <= max_tris:
		return mesh
	var im := ImporterMesh.new()
	for s in mesh.get_surface_count():
		im.add_surface(mesh.surface_get_primitive_type(s), _plain(mesh.surface_get_arrays(s)), [], {}, mesh.surface_get_material(s))
	im.generate_lods(25.0, 60.0, [])
	var out := ArrayMesh.new()
	for s in im.get_surface_count():
		var arrays := im.get_surface_arrays(s)
		var budget := maxi(12, max_tris * (mesh.surface_get_array_index_len(s) / 3) / total)
		for lod in im.get_surface_lod_count(s):
			var idx := im.get_surface_lod_indices(s, lod)
			if idx.size() / 3 < budget:
				break
			arrays[Mesh.ARRAY_INDEX] = idx
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		out.surface_set_material(s, im.get_surface_material(s))
	return out


## The whole model as one mesh with a surface per material, cut down to about max_tris
## triangles in all, leaving out meshes whose names contain any of skip. Plain opaque colors
## are baked into vertex colors and share one material per finish, so a car with thirty paint,
## trim and rubber materials draws in a handful of calls.
static func load_merged(scene: PackedScene, max_tris: int, skip: Array = []) -> ArrayMesh:
	var root: Node3D = scene.instantiate()
	var by_material := {}
	var finishes := {}
	var total := 0
	var keep := []
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var drop := false
		for word in skip:
			if String(mi.name).contains(word):
				drop = true
		if drop:
			continue
		var t := Transform3D.IDENTITY
		var node: Node = mi
		while node != root:
			t = node.transform * t
			node = node.get_parent()
		keep.append([mi.mesh, t, t * mi.mesh.get_aabb()])
	# Only parts touching the biggest part (the body), so stray props it came with are left out
	var body := AABB()
	for k in keep:
		if k[2].get_longest_axis_size() > body.get_longest_axis_size():
			body = k[2]
	body = body.grow(body.get_longest_axis_size() * 0.2)
	keep = keep.filter(func(k): return body.intersects(k[2]))
	for k in keep:
		total += _tris(k[0])
	for k in keep:
		var mesh: Mesh = k[0]
		var share := maxi(12, max_tris * _tris(mesh) / maxi(total, 1))
		var small := simplify(mesh, share)
		for s in small.get_surface_count():
			var mat := small.surface_get_material(s)
			var key: Variant = mat
			var src: Mesh = small
			var si := s
			if mat is BaseMaterial3D and not mat.albedo_texture and mat.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
				# Bake the color into the vertices and file it under its finish
				var arrays := _plain(small.surface_get_arrays(s))
				var colors := PackedColorArray()
				colors.resize(arrays[Mesh.ARRAY_VERTEX].size())
				colors.fill(mat.albedo_color)
				arrays[Mesh.ARRAY_COLOR] = colors
				var tmp := ArrayMesh.new()
				tmp.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
				src = tmp
				si = 0
				key = "flat_%d_%d" % [roundi(mat.metallic * 2.0), roundi(mat.roughness * 3.0)]
				if not finishes.has(key):
					var f := StandardMaterial3D.new()
					f.vertex_color_use_as_albedo = true
					f.vertex_color_is_srgb = true
					f.metallic = roundi(mat.metallic * 2.0) / 2.0
					f.roughness = clampf(roundi(mat.roughness * 3.0) / 3.0, 0.15, 1.0)
					finishes[key] = f
			if not by_material.has(key):
				by_material[key] = SurfaceTool.new()
			by_material[key].append_from(src, si, k[1])
	root.free()
	var out := ArrayMesh.new()
	for key in by_material:
		var st: SurfaceTool = by_material[key]
		st.commit(out)
		out.surface_set_material(out.get_surface_count() - 1, finishes[key] if finishes.has(key) else key)
	return out


## Surface arrays with only the usual channels, so meshes with extra custom data can be rebuilt
static func _plain(arrays: Array) -> Array:
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	for k in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_INDEX]:
		out[k] = arrays[k]
	return out


static func _tris(mesh: Mesh) -> int:
	var n := 0
	for s in mesh.get_surface_count():
		n += mesh.surface_get_array_index_len(s) / 3
	return n


## Draws parts at every transform, grouped in square cells, each cell shown from range_begin
## to range_end
static func scatter(parent: Node3D, parts: Array, transforms: Array, cell := 40.0, range_end := 0.0, material: Material = null, shadow := true, range_begin := 0.0) -> void:
	var cells := {}
	for t: Transform3D in transforms:
		var key := Vector2i(floori(t.origin.x / cell), floori(t.origin.z / cell))
		if not cells.has(key):
			cells[key] = []
		cells[key].append(t)
	for key in cells:
		var center := Vector3((key.x + 0.5) * cell, 0.0, (key.y + 0.5) * cell)
		for part in parts:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = part[0]
			mm.instance_count = cells[key].size()
			for i in cells[key].size():
				var t: Transform3D = cells[key][i]
				mm.set_instance_transform(i, Transform3D(t.basis, t.origin - center) * part[1])
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			mi.position = center
			mi.material_override = material
			mi.visibility_range_begin = range_begin
			mi.visibility_range_end = range_end
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			parent.add_child(mi)
