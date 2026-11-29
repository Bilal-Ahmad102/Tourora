class_name PlantSpawn
extends Resource

## One kind of plant for VegetationScatter to place.

## Plant model. Each mesh inside it is treated as a separate variant.
@export var scene: PackedScene
## Use this mesh instead of a scene, such as a GrassClumpMesh
@export var mesh: Mesh
## Number of ground spots to find
@export var count := 500
## Plants placed around each spot, within half a meter. Lets dense grass
## need far fewer startup raycasts than plants.
@export var per_hit := 1
## How far extra plants land from their spot, in meters each way
@export var spread := 0.5
## Replaces the mesh's own material, such as a grass material with a longer fade
@export var material: Material
@export var min_scale := 0.8
@export var max_scale := 1.2
## Plants grow in this many patches. 0 spreads them evenly instead.
@export var clusters := 20
## Rough radius of each patch in meters
@export var cluster_radius := 6.0
## Keeps plants out of the bare dirt around the lighthouse
@export var min_center_distance := 20.0
## Plants thin out gradually over this many meters past min_center_distance
@export var center_falloff := 0.0
## When above 0, keeps plants within this many meters of the lighthouse, such as
## small flowers that would disappear in the tall grass farther out
@export var max_center_distance := 0.0
## When above 0, only places plants within this many meters of the cliff edge
@export var edge_distance := 0.0
@export var cast_shadow := false
## Plants farther than this from the camera aren't drawn
@export var visible_distance := 60.0
## Uses only this many of the model's variants, the lightest ones, since each
## variant costs a draw call per chunk
@export var max_variants := 3
