extends StaticBody3D

## Draws the full tree up close and a light version past lod_distance. Shadows always
## come from the light version, since leaf cards drawn into every shadow cascade were
## the biggest cost in the scene.

@export var lod_distance := 40.0
## The full-detail model
@export var near_model: Node3D
## The light model, drawn past lod_distance
@export var far_model: Node3D
## A second copy of the light model that only casts shadows while the full one shows
@export var shadow_model: Node3D

const MARGIN = 2.0


func _ready() -> void:
	setup(near_model, 0.0, lod_distance, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	setup(far_model, lod_distance, 0.0, GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
	setup(shadow_model, 0.0, lod_distance, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)


func setup(model: Node3D, begin: float, end: float, shadow: GeometryInstance3D.ShadowCastingSetting) -> void:
	if not model:
		return
	for mesh in model.find_children("*", "GeometryInstance3D", true, false):
		mesh.visibility_range_begin = begin
		mesh.visibility_range_begin_margin = MARGIN if begin > 0.0 else 0.0
		mesh.visibility_range_end = end
		mesh.visibility_range_end_margin = MARGIN if end > 0.0 else 0.0
		mesh.cast_shadow = shadow
