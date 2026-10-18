extends Node3D

## Hides the leftover world box from the Blender export and gives the building,
## deck and ramp trimesh collision. Skips the ground sheet and its grass tufts,
## and colors the tufts, which import white.

const WORLD_BOX_SIZE = 100.0


func _ready() -> void:
	var grass := StandardMaterial3D.new()
	grass.albedo_color = Color(0.34, 0.42, 0.19)
	grass.roughness = 0.9
	grass.cull_mode = BaseMaterial3D.CULL_DISABLED

	for mesh in find_children("*", "MeshInstance3D", true, false):
		if mesh.name.begins_with("Veg_"):
			mesh.material_override = grass
			continue
		if mesh.name == "Plane":
			continue
		if (mesh.global_transform * mesh.get_aabb()).size.x > WORLD_BOX_SIZE:
			mesh.visible = false
		else:
			mesh.create_trimesh_collision()
