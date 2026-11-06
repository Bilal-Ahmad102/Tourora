@tool
class_name BabusarProps
extends Node3D

## The buildings, stalls, signs and parked cars at Babusar Top, laid out along the real road
## through the parking area. The SCO Tourist Center and the radio tower stand where
## OpenStreetMap has them, the other buildings where satellite photos show them. Built in code
## from simple shapes, so the layout follows the terrain data.

@export var terrain: BabusarTerrain
## Moved in front of the milestone when the map starts
@export var player: Node3D
@export var seed := 11
@export_group("Materials")
@export var stone: Material
## Dry-stacked slate, for retaining walls and plinths
@export var stone_wall: Material
@export var plaster: Material
@export var concrete: Material
@export var roof_metal: Material
@export var planks: Material
@export var steel: Material
@export var milestone_face: Texture2D
@export var pass_board_face: Texture2D
@export var flag_texture: Texture2D
## Eight shop boards, 2 across and 4 down
@export var shop_signs: Texture2D
## Shelves of snacks in the top half, a counter of food in the bottom half
@export var stall_goods: Texture2D
@export var quilt: Texture2D
@export var pizza_sign: Texture2D
@export var info_sign: Texture2D
@export var canvas_texture: Texture2D
@export_group("Cars")
@export var cars: Array[PackedScene] = []
## Real length of each car type in meters; the models are scaled to it
@export var car_lengths: PackedFloat32Array = []
## How often each car type is picked
@export var car_weights: PackedFloat32Array = []
## Parts left out of the car models, by name: ground planes and studio backdrops they came with
@export var car_skip: PackedStringArray = []
## Share of parking spaces that have a car in them
@export_range(0.0, 1.0) var parked := 0.7
@export var motorbikes := 22
## Scanned motorbike; without it a simple one is built from boxes
@export var motorbike_model: PackedScene
@export_group("Models")
## Scanned props from Poly Haven
@export var chair_model: PackedScene
@export var crate_models: Array[PackedScene] = []
@export var gas_models: Array[PackedScene] = []
@export var box_model: PackedScene
@export var coffee_cart_model: PackedScene
@export var trash_model: PackedScene
@export var pole_model: PackedScene
@export var barrier_model: PackedScene
@export var bag_model: PackedScene
## Parked once near the east end of the parking area
@export var tractor: PackedScene
@export_group("")

const FLAGPOLE = preload("res://Scenes/LighthouseProps/flagpole.tscn")
const TARP_COLORS = [Color(0.85, 0.12, 0.1), Color(0.9, 0.3, 0.45), Color(0.95, 0.42, 0.08), Color(0.15, 0.35, 0.75), Color(0.85, 0.12, 0.1), Color(0.95, 0.8, 0.15)]

var rng := RandomNumberGenerator.new()
var road: Array[Vector3] = []
var plaza: Dictionary
## Spots already taken, as [center, radius], so props never overlap
var taken := []
var tarps := []
var colors := {}
var sign_mats := []
var shelf_mat: StandardMaterial3D
var counter_mat: StandardMaterial3D
var quilt_mat: StandardMaterial3D
var canvas: StandardMaterial3D
## Plastic chairs to place once all stalls are up: [transform, red]
var chairs := []
## Overhead cables, as transforms of unit boxes
var cables: Array[Transform3D] = []
## Clutter around the stalls, placed once all stalls are up
var crates := []
var gas := []
var boxes := []
var carts := []
var trash := []
var bags := []


func _ready() -> void:
	if not terrain or not terrain.meta:
		return
	rng.seed = seed
	plaza = terrain.meta.plaza
	for p in terrain.meta.road:
		road.append(Vector3(p[0], p[2], p[1]))
	for c in TARP_COLORS:
		var m := _color(c, 0.75)
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		tarps.append(m)
	for i in 8:
		sign_mats.append(_atlas(shop_signs, Vector2(0.5, 0.25), Vector2((i % 2) * 0.5, (i / 2) * 0.25)))
	shelf_mat = _atlas(stall_goods, Vector2(1, 0.5), Vector2.ZERO)
	counter_mat = _atlas(stall_goods, Vector2(1, 0.5), Vector2(0, 0.5))
	quilt_mat = StandardMaterial3D.new()
	quilt_mat.albedo_texture = quilt
	quilt_mat.roughness = 0.9
	quilt_mat.uv1_triplanar = true
	quilt_mat.uv1_scale = Vector3(0.7, 0.7, 0.7)
	quilt_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	canvas = StandardMaterial3D.new()
	canvas.albedo_texture = canvas_texture
	canvas.roughness = 0.9
	canvas.uv1_triplanar = true
	canvas.uv1_scale = Vector3(0.3, 0.3, 0.3)
	_buildings()
	_tower(Vector2(-12, -117), 24.0)
	_landmarks()
	_flag_masts()
	_stalls()
	_car_park()
	_motorbikes()
	_park_tractor()
	_chairs()
	_clutter()
	_wires()
	_barriers()
	for group in ["Buildings", "Landmarks", "Stalls", "RadioTower"]:
		_merge(get_node(group))


## Joins a group's plain meshes into one mesh per material, so a whole row of stalls costs a
## few draw calls instead of hundreds
func _merge(root: Node3D) -> void:
	var by_material := {}
	for child in root.get_children():
		if child is MeshInstance3D:
			var key: Material = child.material_override
			if not by_material.has(key):
				by_material[key] = []
			by_material[key].append(child)
	for mat in by_material:
		var st := SurfaceTool.new()
		for mi: MeshInstance3D in by_material[mat]:
			st.append_from(mi.mesh, 0, mi.transform)
			mi.free()
		_mesh(st.commit(), mat, Transform3D.IDENTITY, root)


## A plain colored material, shared by every prop of that color
func _color(c: Color, rough := 0.8) -> StandardMaterial3D:
	var key := c.to_html() + str(rough)
	if not colors.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = rough
		colors[key] = m
	return colors[key]


## A material showing one region of a texture atlas
func _atlas(tex: Texture2D, scale: Vector2, offset: Vector2) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.roughness = 0.7
	m.uv1_scale = Vector3(scale.x, scale.y, 1)
	m.uv1_offset = Vector3(offset.x, offset.y, 0)
	return m


## How far inside the parking area ellipse a point is: below 1 inside
func _plaza_r(p: Vector2) -> float:
	var c := Vector2(plaza.center[0], plaza.center[1])
	var d := (p - c).rotated(-float(plaza.angle))
	return Vector2(d.x / float(plaza.radii[0]), d.y / float(plaza.radii[1])).length()


func _free(p: Vector2, r: float) -> bool:
	for t in taken:
		if p.distance_to(t[0]) < r + t[1]:
			return false
	return true


func _take(p: Vector2, r: float) -> void:
	taken.append([p, r])


## Road points inside the parking area, with the direction along the road
func _plaza_road() -> Array:
	var out := []
	for i in range(1, road.size() - 1):
		var p := Vector2(road[i].x, road[i].z)
		if _plaza_r(p) < 0.97:
			var dir := Vector2(road[i + 1].x - road[i - 1].x, road[i + 1].z - road[i - 1].z).normalized()
			out.append([p, dir])
	return out


func _ground(p: Vector2) -> float:
	return terrain.height_at(p.x, p.y)


## Turns things standing at p to lean with the ground, measured across a car's length
func _tilt(p: Vector2) -> Basis:
	var gx := _ground(p + Vector2(1.5, 0)) - _ground(p - Vector2(1.5, 0))
	var gz := _ground(p + Vector2(0, 1.5)) - _ground(p - Vector2(0, 1.5))
	var up := Vector3(-gx, 3.0, -gz).normalized()
	return Basis(Quaternion(Vector3.UP, up))


## Lowest ground under a footprint, so buildings never float on a slope
func _base(p: Vector2, half: Vector2, yaw: float) -> float:
	var lo := INF
	for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2.ZERO]:
		var q: Vector2 = p + (c * half).rotated(-yaw)
		lo = minf(lo, _ground(q))
	return lo


## Highest ground under a footprint
func _top(p: Vector2, half: Vector2, yaw: float) -> float:
	var hi := -INF
	for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2.ZERO]:
		var q: Vector2 = p + (c * half).rotated(-yaw)
		hi = maxf(hi, _ground(q))
	return hi


func _mesh(mesh: Mesh, mat: Material, xform: Transform3D, parent: Node3D, shadow := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.transform = xform
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _box(size: Vector3, mat: Material, xform: Transform3D, parent: Node3D) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	return _mesh(b, mat, xform, parent)


## A flat picture facing local +Z
func _quad(size: Vector2, mat: Material, xform: Transform3D, parent: Node3D) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = size
	return _mesh(q, mat, xform, parent, false)


func _solid(size: Vector3, xform: Transform3D, parent: Node3D) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.transform = xform
	body.add_child(shape)
	parent.add_child(body)


## A thin bar from a to b, as a transform of a unit box
func _bar(a: Vector3, b: Vector3, thickness: float) -> Transform3D:
	var dir := b - a
	var up := Vector3.UP if absf(dir.normalized().y) < 0.99 else Vector3.RIGHT
	var basis := Basis.looking_at(dir.normalized(), up)
	return Transform3D(basis.scaled_local(Vector3(thickness, thickness, dir.length())), (a + b) * 0.5)


## A hanging cable from a to b that sags in the middle
func _cable(a: Vector3, b: Vector3, sag: float, out: Array[Transform3D], thickness := 0.025) -> void:
	var steps := clampi(int(a.distance_to(b) / 4.0), 4, 60)
	var last := a
	for i in range(1, steps + 1):
		var t := float(i) / steps
		var p := a.lerp(b, t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0)
		out.append(_bar(last, p, thickness))
		last = p


## A box building with windows and a door on its front (local +Z), and a flat roof with a
## colored band around the edge or a pitched tin roof. Returns the height of the roof.
func _house(center: Vector2, size: Vector2, yaw: float, wall: Material, roof: Material, trim: Material, pitched: bool, parent: Node3D, base := NAN) -> float:
	var basis := Basis(Vector3.UP, yaw)
	if is_nan(base):
		base = _base(center, size * 0.5, yaw) - 0.4
	var h := 3.6
	var o := Vector3(center.x, base, center.y)
	_box(Vector3(size.x, h, size.y), wall, Transform3D(basis, o + Vector3(0, h * 0.5, 0)), parent)
	_solid(Vector3(size.x, h, size.y), Transform3D(basis, o + Vector3(0, h * 0.5, 0)), parent)
	var dark := _color(Color(0.1, 0.11, 0.12), 0.2)
	var frame := _color(Color(0.92, 0.92, 0.9), 0.5)
	for side in [-1.0, 1.0]:
		var n := int(size.x / 3.2)
		for k in n:
			var x := (k - (n - 1) * 0.5) * 3.2
			if side > 0 and k == n / 2:
				# Door in the middle of the front
				_box(Vector3(1.1, 2.2, 0.06), _color(Color(0.45, 0.28, 0.18)), Transform3D(basis, o + basis * Vector3(x, 1.1, side * (size.y * 0.5 + 0.02))), parent)
				continue
			_box(Vector3(1.5, 1.2, 0.05), dark, Transform3D(basis, o + basis * Vector3(x, 1.9, side * (size.y * 0.5 + 0.02))), parent)
			_box(Vector3(1.7, 0.12, 0.12), frame, Transform3D(basis, o + basis * Vector3(x, 1.25, side * (size.y * 0.5 + 0.05))), parent)
	if pitched:
		var prism := PrismMesh.new()
		prism.size = Vector3(size.y + 0.8, 1.5, size.x + 0.8)
		_mesh(prism, roof, Transform3D(Basis(Vector3.UP, yaw + PI / 2.0), o + Vector3(0, h + 0.75, 0)), parent)
		return base + h + 1.5
	_box(Vector3(size.x + 0.4, 0.25, size.y + 0.4), roof, Transform3D(basis, o + Vector3(0, h + 0.12, 0)), parent)
	if trim:
		for s in [-1.0, 1.0]:
			_box(Vector3(size.x + 0.5, 0.5, 0.1), trim, Transform3D(basis, o + basis * Vector3(0, h + 0.1, s * (size.y * 0.5 + 0.25))), parent)
			_box(Vector3(0.1, 0.5, size.y + 0.5), trim, Transform3D(basis, o + basis * Vector3(s * (size.x * 0.5 + 0.25), h + 0.1, 0)), parent)
	return base + h + 0.25


## A flagpole; bare leaves off its concrete foot, for poles on roofs and towers
func _flag(at: Vector3, scale: float, parent: Node3D, bare := false) -> void:
	var flag: Node3D = FLAGPOLE.instantiate()
	if flag.has_node("Flag") and flag_texture:
		flag.get_node("Flag").texture = flag_texture
	if bare and flag.has_node("Base"):
		flag.get_node("Base").free()
	flag.position = at
	flag.scale = Vector3.ONE * scale
	parent.add_child(flag)


## Faces local +Z toward the nearest point of the road
func _facing_road(p: Vector2) -> float:
	var best := Vector2.ZERO
	var best_d := INF
	for q in road:
		var d := p.distance_squared_to(Vector2(q.x, q.z))
		if d < best_d:
			best_d = d
			best = Vector2(q.x, q.z)
	var to := best - p
	return atan2(to.x, to.y)


func _buildings() -> void:
	var root := Node3D.new()
	root.name = "Buildings"
	add_child(root)
	var pink := _color(Color(0.85, 0.3, 0.38), 0.6)
	# The SCO Tourist Center from its OSM outline, white with a pink band under the roof
	for b in terrain.meta.buildings:
		var pts: Array = b.outline
		if pts.size() < 5:
			continue
		var a := Vector2(pts[0][0], pts[0][1])
		var c1 := Vector2(pts[1][0], pts[1][1])
		var c2 := Vector2(pts[2][0], pts[2][1])
		var center := Vector2.ZERO
		for i in pts.size() - 1:
			center += Vector2(pts[i][0], pts[i][1])
		center /= pts.size() - 1
		var along := (c1 - a).normalized()
		var yaw := atan2(along.x, along.y)
		var size := Vector2(c1.distance_to(c2), a.distance_to(c1))
		var top := _house(center, size, yaw, plaster, concrete, pink, false, root)
		_take(center, maxf(size.x, size.y) * 0.6)
		if b.tags.get("name", "") != "":
			_flag(Vector3(center.x, top, center.y) + Basis(Vector3.UP, yaw) * Vector3(size.x * 0.3, 0, size.y * 0.3), 0.8, root, true)
	_rest_house(Vector2(-84, -26), root)
	# Satellite photos: a white house with a blue roof and a long white row of shops north of
	# the road, a lime green hut and Pizza King south of it
	var blue := _color(Color(0.18, 0.4, 0.75), 0.5)
	var at := Vector2(5, -27)
	_house(at, Vector2(13, 8), _facing_road(at), plaster, blue, null, true, root)
	_take(at, 8.0)
	at = Vector2(58, -31)
	var yaw := _facing_road(at)
	_house(at, Vector2(24, 7), yaw, plaster, roof_metal, null, true, root)
	for k in 5:
		var p := at + Vector2((k - 2) * 4.6, 3.55).rotated(-yaw)
		_quad(Vector2(4.0, 1.0), sign_mats[(k * 3) % 8], Transform3D(Basis(Vector3.UP, yaw), Vector3(p.x, _ground(p) + 3.0, p.y)), root)
	_take(at, 13.0)
	at = Vector2(-6, 58)
	var green: StandardMaterial3D = planks.duplicate()
	green.albedo_color = Color(0.7, 1.6, 0.35)
	_house(at, Vector2(4.5, 4.0), _facing_road(at), green, _color(Color(0.3, 0.7, 0.1), 0.5), null, true, root)
	_take(at, 3.5)
	_pizza_king(Vector2(-5, 30), root)


## The rest house at the west end, up on a stone wall above the road with steps to its terrace,
## after the white building with the pink roof band in the walk-around video
func _rest_house(at: Vector2, parent: Node3D) -> void:
	var size := Vector2(22, 11)
	var yaw := _facing_road(at)
	var basis := Basis(Vector3.UP, yaw)
	var terrace := 3.0
	var plinth := Vector2(size.x + 2.0, size.y + terrace + 1.0)
	# The plinth reaches forward to make the terrace
	var pc := at + Vector2(0, terrace * 0.5).rotated(-yaw)
	# The back is dug into the slope, so the wall stands highest at the front
	var bottom := _base(pc, plinth * 0.5, yaw) - 0.5
	var top := lerpf(bottom, _top(pc, plinth * 0.5, yaw), 0.6)
	var ph := top - bottom
	_box(Vector3(plinth.x, ph, plinth.y), stone_wall, Transform3D(basis, Vector3(pc.x, bottom + ph * 0.5, pc.y)), parent)
	_solid(Vector3(plinth.x, ph, plinth.y), Transform3D(basis, Vector3(pc.x, bottom + ph * 0.5, pc.y)), parent)
	var back := at - Vector2(0, terrace * 0.5 - 0.5).rotated(-yaw)
	_house(back, size, yaw, plaster, concrete, _color(Color(0.85, 0.3, 0.38), 0.6), false, parent, top)
	# Railing along the terrace edge, with a gap for the steps
	var white := _color(Color(0.95, 0.95, 0.93), 0.5)
	var front := plinth.y * 0.5 - 0.15
	for k in range(-11, 12):
		if absi(k) <= 1:
			continue
		_box(Vector3(0.08, 1.0, 0.08), white, Transform3D(basis, Vector3(pc.x, top + 0.5, pc.y) + basis * Vector3(k * 1.0, 0, front)), parent)
	for s in [-1.0, 1.0]:
		_box(Vector3(9.5, 0.08, 0.08), white, Transform3D(basis, Vector3(pc.x, top + 1.0, pc.y) + basis * Vector3(s * 6.5, 0, front)), parent)
	# Steps down to the road
	var step_h := 0.25
	var n := ceili(ph / step_h)
	for k in n:
		var z := plinth.y * 0.5 + 0.2 + k * 0.32
		var p := pc + Vector2(0, z).rotated(-yaw)
		var y_top := top - (k + 1) * step_h
		var g := _ground(p) - 0.3
		if y_top < g:
			break
		_box(Vector3(2.4, y_top - g + step_h, 0.34), concrete, Transform3D(basis, Vector3(p.x, (y_top + step_h + g) * 0.5, p.y)), parent)
		_solid(Vector3(2.4, y_top - g + step_h, 0.34), Transform3D(basis, Vector3(p.x, (y_top + step_h + g) * 0.5, p.y)), parent)
	if info_sign:
		var m := StandardMaterial3D.new()
		m.albedo_texture = info_sign
		m.roughness = 0.6
		_quad(Vector2(3.6, 1.35), m, Transform3D(basis, Vector3(pc.x, bottom + ph * 0.55, pc.y) + basis * Vector3(-5.5, 0, plinth.y * 0.5 + 0.03)), parent)
	_flag(Vector3(back.x, top + 3.85, back.y) + basis * Vector3(size.x * 0.4, 0, size.y * 0.3), 0.8, parent, true)
	_take(pc, 13.0)
	# Traffic cones along the road below the wall
	var cone := CylinderMesh.new()
	cone.top_radius = 0.03
	cone.bottom_radius = 0.18
	cone.height = 0.7
	for k in 6:
		var p := pc + Vector2((k - 2.5) * 3.0, plinth.y * 0.5 + 4.5).rotated(-yaw)
		_mesh(cone, _color(Color(1.0, 0.35, 0.05), 0.6), Transform3D(Basis.IDENTITY, Vector3(p.x, _ground(p) + 0.35, p.y)), parent)


## Pizza King, south of the road where OpenStreetMap has it: a red shop board and a red umbrella
func _pizza_king(at: Vector2, parent: Node3D) -> void:
	var yaw := _facing_road(at)
	var basis := Basis(Vector3.UP, yaw)
	var top := _house(at, Vector2(8, 5), yaw, _color(Color(0.75, 0.12, 0.12), 0.6), roof_metal, null, false, parent)
	if pizza_sign:
		var m := StandardMaterial3D.new()
		m.albedo_texture = pizza_sign
		m.roughness = 0.6
		var p := at + Vector2(0, 2.56).rotated(-yaw)
		_quad(Vector2(6.0, 1.5), m, Transform3D(basis, Vector3(p.x, top - 0.9, p.y)), parent)
	var u := at + Vector2(-2.5, 5.0).rotated(-yaw)
	var y := _ground(u)
	_box(Vector3(0.06, 2.4, 0.06), steel, Transform3D(Basis.IDENTITY, Vector3(u.x, y + 1.2, u.y)), parent)
	var shade := CylinderMesh.new()
	shade.top_radius = 0.05
	shade.bottom_radius = 1.6
	shade.height = 0.6
	shade.radial_segments = 8
	_mesh(shade, tarps[0], Transform3D(Basis.IDENTITY, Vector3(u.x, y + 2.5, u.y)), parent)
	chairs.append([Transform3D(Basis(Vector3.UP, yaw + 2.5), Vector3(u.x + 0.9, y, u.y)), true])
	chairs.append([Transform3D(Basis(Vector3.UP, yaw - 0.6), Vector3(u.x - 0.9, y, u.y + 0.3)), true])
	_take(at, 5.5)


## A steel lattice radio mast with a few dish antennas
func _tower(at: Vector2, height: float) -> void:
	var root := Node3D.new()
	root.name = "RadioTower"
	add_child(root)
	var y0 := _ground(at)
	var segments := []
	var levels := int(height / 2.0)
	var corner := func(level: int, k: int) -> Vector3:
		var t := float(level) / levels
		var w := lerpf(1.6, 0.35, t)
		var c: Vector3 = [Vector3(-1, 0, -1), Vector3(1, 0, -1), Vector3(1, 0, 1), Vector3(-1, 0, 1)][k]
		return Vector3(at.x, y0 + t * height, at.y) + c * w
	for l in levels:
		for k in 4:
			var a: Vector3 = corner.call(l, k)
			var b: Vector3 = corner.call(l + 1, k)
			var c: Vector3 = corner.call(l + 1, (k + 1) % 4)
			segments.append([a, b, 0.09])
			segments.append([a, c, 0.04])
			segments.append([b, c, 0.04])
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var bar := BoxMesh.new()
	bar.size = Vector3.ONE
	mm.mesh = bar
	mm.instance_count = segments.size()
	for i in segments.size():
		mm.set_instance_transform(i, _bar(segments[i][0], segments[i][1], segments[i][2]))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = steel
	root.add_child(mi)
	var dish := CylinderMesh.new()
	dish.top_radius = 0.6
	dish.bottom_radius = 0.45
	dish.height = 0.25
	dish.radial_segments = 16
	for k in 3:
		var y := y0 + height * (0.6 + 0.12 * k)
		var yaw := k * 2.1
		var xform := Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, PI / 2.0), Vector3(at.x, y, at.y) + Vector3(sin(yaw), 0, cos(yaw)) * 0.8)
		_mesh(dish, concrete, xform, root)
	_take(at, 4.0)


## The stone milestone with its distance tables, the Babusar Pass board and a flag beside them
func _landmarks() -> void:
	var root := Node3D.new()
	root.name = "Landmarks"
	add_child(root)
	var along := _plaza_road()
	if along.is_empty():
		return
	# West end of the parking area, on the south side of the road, facing it
	var spot: Array = along[int(along.size() * 0.12)]
	var p: Vector2 = spot[0]
	var dir: Vector2 = spot[1]
	var side := Vector2(-dir.y, dir.x)
	if side.y < 0:
		side = -side
	var at := p + side * 9.0
	var yaw := atan2(-side.x, -side.y)
	var basis := Basis(Vector3.UP, yaw)
	var y := _base(at, Vector2(3.2, 0.5), yaw)
	# Stone body with a curved crest like a gable, rising to the round badge in the middle
	var outline := PackedVector2Array([Vector2(-3.1, 0), Vector2(3.1, 0), Vector2(3.1, 2.9), Vector2(2.4, 2.9)])
	for k in 9:
		var t := float(k) / 8.0
		outline.append(Vector2(lerpf(2.2, 0.6, t), 2.95 + 0.55 * smoothstep(0.0, 1.0, t)))
	outline.append_array([Vector2(0.55, 3.9), Vector2(-0.55, 3.9)])
	for k in 9:
		var t := 1.0 - float(k) / 8.0
		outline.append(Vector2(-lerpf(2.2, 0.6, t), 2.95 + 0.55 * smoothstep(0.0, 1.0, t)))
	outline.append(Vector2(-2.4, 2.9))
	outline.append(Vector2(-3.1, 2.9))
	_mesh(_extrude(outline, 0.8), stone, Transform3D(basis, Vector3(at.x, y - 0.1, at.y)), root)
	_solid(Vector3(6.2, 3.0, 0.8), Transform3D(basis, Vector3(at.x, y + 1.5, at.y)), root)
	if milestone_face:
		var face := QuadMesh.new()
		face.size = Vector2(6.2, 4.0)
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = milestone_face
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		mat.roughness = 0.6
		_mesh(face, mat, Transform3D(basis, Vector3(at.x, y + 2.0 - 0.1, at.y) + basis * Vector3(0, 0, 0.41)), root, false)
	_take(at, 4.5)
	if player and not Engine.is_editor_hint():
		var spawn := at - side * 6.0
		player.global_position = Vector3(spawn.x, _ground(spawn) + 0.3, spawn.y)
		player.global_basis = Basis(Vector3.UP, yaw + PI)

	# The Babusar Pass board, 18 m along the road
	var spot2: Array = along[mini(int(along.size() * 0.12) + 9, along.size() - 1)]
	var at2: Vector2 = spot2[0] + side * 8.0
	var y2 := _ground(at2)
	var board_basis := Basis(Vector3.UP, yaw + 0.25)
	if pass_board_face:
		var board := QuadMesh.new()
		board.size = Vector2(2.4, 1.52)
		var mat2 := StandardMaterial3D.new()
		mat2.albedo_texture = pass_board_face
		mat2.roughness = 0.5
		_mesh(board, mat2, Transform3D(board_basis, Vector3(at2.x, y2 + 2.2, at2.y) + board_basis * Vector3(0, 0, 0.04)), root, false)
	_box(Vector3(2.5, 1.62, 0.06), steel, Transform3D(board_basis, Vector3(at2.x, y2 + 2.2, at2.y)), root)
	for s in [-1.0, 1.0]:
		_box(Vector3(0.08, 3.0, 0.08), steel, Transform3D(board_basis, Vector3(at2.x, y2 + 1.4, at2.y) + board_basis * Vector3(s * 1.0, 0, -0.06)), root)
	_take(at2, 2.5)

	var at3 := at - dir * 6.0
	_flag(Vector3(at3.x, _ground(at3), at3.y), 1.0, root)
	_take(at3, 1.5)


## Tall masts with flags standing over the bazaar here and there, as in the walk-around video
func _flag_masts() -> void:
	var root := get_node("Landmarks")
	var along := _plaza_road()
	for k in 5:
		var spot: Array = along[int(along.size() * (0.2 + 0.15 * k))]
		var dir: Vector2 = spot[1]
		var at: Vector2 = spot[0] + Vector2(-dir.y, dir.x) * (6.0 if k % 2 == 0 else -6.0)
		if not _free(at, 0.6):
			continue
		_flag(Vector3(at.x, _ground(at), at.y), 1.3, root)
		_take(at, 0.6)


## Rows of stalls facing the road on both sides: tin-roofed shops with boards and canopies,
## tea tents lined with quilts, stone huts and white tents
func _stalls() -> void:
	var root := Node3D.new()
	root.name = "Stalls"
	add_child(root)
	var along := _plaza_road()
	for side_sign in [-1.0, 1.0]:
		for offset in [9.5, 22.0]:
			var last := Vector2(INF, INF)
			for spot in along:
				var dir: Vector2 = spot[1]
				var side: Vector2 = Vector2(-dir.y, dir.x) * side_sign
				var at: Vector2 = spot[0] + side * offset
				if at.distance_to(last) < 3.8 or _plaza_r(at) > 0.93:
					continue
				if terrain.ground_at(at.x, at.y).r < minf(offset - 2.0, 24.0) or not _free(at, 2.0):
					continue
				last = at
				if rng.randf() < 0.05:
					continue
				# Open front toward the road
				var yaw := atan2(-side.x, -side.y)
				if _stall(at, yaw, root):
					_take(at, 1.9)


## A stall on a level floor; on sloping ground a dry stone plinth holds the floor up. Returns
## false where the ground is too steep for one.
func _stall(at: Vector2, yaw: float, parent: Node3D) -> bool:
	var basis := Basis(Vector3.UP, yaw)
	var lo := _base(at, Vector2(1.8, 1.6), yaw)
	var y := _top(at, Vector2(1.8, 1.6), yaw)
	if y - lo > 1.3:
		return false
	if y - lo > 0.12:
		var ph := y - lo + 0.4
		var plinth := Transform3D(basis, Vector3(at.x, y - ph * 0.5, at.y))
		_box(Vector3(3.8, ph, 3.4), stone_wall, plinth, parent)
		_solid(Vector3(3.8, ph, 3.4), plinth, parent)
	var kind := rng.randf()
	var w := rng.randf_range(3.0, 3.6)
	var d := rng.randf_range(2.6, 3.2)
	var o := Vector3(at.x, y, at.y)
	var tarp: Material = tarps[rng.randi() % tarps.size()]
	if kind < 0.55:
		# Timber shop under a tin roof: shelves of snacks at the back, a counter of food at the
		# front, a painted board over it and a canopy reaching toward the road
		var h := 2.6
		for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			_box(Vector3(0.12, h, 0.12), planks, Transform3D(basis, o + basis * Vector3(c.x * w * 0.5, h * 0.5, c.y * d * 0.5)), parent)
		_box(Vector3(w, h, 0.08), planks, Transform3D(basis, o + basis * Vector3(0, h * 0.5, -d * 0.5)), parent)
		_quad(Vector2(w - 0.3, h - 0.7), shelf_mat, Transform3D(basis, o + basis * Vector3(0, h * 0.5 + 0.2, -d * 0.5 + 0.06)), parent)
		for s in [-1.0, 1.0]:
			_box(Vector3(0.05, h, d), roof_metal, Transform3D(basis, o + basis * Vector3(s * w * 0.5, h * 0.5, 0)), parent)
		_box(Vector3(w + 0.6, 0.05, d + 0.6), roof_metal, Transform3D(basis * Basis(Vector3.RIGHT, 0.06), o + basis * Vector3(0, h + 0.05, 0)), parent)
		_box(Vector3(w - 0.3, 0.9, 0.6), planks, Transform3D(basis, o + basis * Vector3(0, 0.75, d * 0.5 - 0.35)), parent)
		_quad(Vector2(w - 0.3, 0.6), counter_mat, Transform3D(basis * Basis(Vector3.RIGHT, -PI / 2.0), o + basis * Vector3(0, 1.21, d * 0.5 - 0.35)), parent)
		var sw := w + 0.4
		_box(Vector3(sw, sw * 0.25, 0.06), planks, Transform3D(basis, o + basis * Vector3(0, h + 0.15 + sw * 0.125, d * 0.5 + 0.3)), parent)
		_quad(Vector2(sw, sw * 0.25), sign_mats[rng.randi() % 8], Transform3D(basis, o + basis * Vector3(0, h + 0.15 + sw * 0.125, d * 0.5 + 0.34)), parent)
		# Two battens hold the board up from the front posts
		for s in [-1.0, 1.0]:
			_box(Vector3(0.07, sw * 0.25 + 0.5, 0.07), planks, Transform3D(basis, o + basis * Vector3(s * sw * 0.4, h - 0.1 + sw * 0.125 + 0.05, d * 0.5 + 0.24)), parent)
		_box(Vector3(w + 0.4, 0.03, 2.0), tarp, Transform3D(basis * Basis(Vector3.RIGHT, 0.18), o + basis * Vector3(0, h - 0.2, d * 0.5 + 1.2)), parent)
		for s in [-1.0, 1.0]:
			_box(Vector3(0.06, h - 0.4, 0.06), steel, Transform3D(basis, o + basis * Vector3(s * w * 0.5, (h - 0.4) * 0.5, d * 0.5 + 2.1)), parent)
		_solid(Vector3(w, h, d), Transform3D(basis, o + basis * Vector3(0, h * 0.5, 0)), parent)
		# Now and then a small flag on a pole over the roof
		if rng.randf() < 0.1:
			_flag(o + basis * Vector3(w * 0.4, h + 0.05, -d * 0.35), 0.4, parent, true)
		var front := o + basis * Vector3(rng.randf_range(-0.6, 0.6), 0, d * 0.5 + 1.3)
		front.y = _ground(Vector2(front.x, front.z))
		var flat := absf(_ground(Vector2(front.x, front.z) + Vector2(1, 0)) - _ground(Vector2(front.x, front.z) - Vector2(1, 0))) < 0.35 \
			and absf(_ground(Vector2(front.x, front.z) + Vector2(0, 1)) - _ground(Vector2(front.x, front.z) - Vector2(0, 1))) < 0.35
		var pick := rng.randf()
		if pick < 0.5 and flat:
			_seating(front, yaw, parent)
		elif pick < 0.62:
			carts.append(_on_ground(front, yaw + rng.randf_range(-0.2, 0.2)))
		_shop_clutter(o, basis, w, d)
	elif kind < 0.72:
		# Tea tent: quilts hung on a timber frame on three sides, a tarp roof, a low table and
		# benches inside
		var h := 2.3
		for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			_box(Vector3(0.1, h + 0.3, 0.1), planks, Transform3D(basis, o + basis * Vector3(c.x * w * 0.5, (h + 0.3) * 0.5, c.y * d * 0.5)), parent)
		_box(Vector3(w, h, 0.04), quilt_mat, Transform3D(basis, o + basis * Vector3(0, h * 0.5, -d * 0.5)), parent)
		for s in [-1.0, 1.0]:
			_box(Vector3(0.04, h, d), quilt_mat, Transform3D(basis, o + basis * Vector3(s * w * 0.5, h * 0.5, 0)), parent)
		_box(Vector3(w + 0.5, 0.03, d + 0.8), tarp, Transform3D(basis * Basis(Vector3.RIGHT, -0.1), o + basis * Vector3(0, h + 0.3, 0.1)), parent)
		_box(Vector3(w * 0.5, 0.06, 0.8), planks, Transform3D(basis, o + basis * Vector3(0, 0.6, 0)), parent)
		for s in [-1.0, 1.0]:
			_box(Vector3(w * 0.6, 0.4, 0.5), planks, Transform3D(basis, o + basis * Vector3(0, 0.3, s * 0.9)), parent)
		_solid(Vector3(w, h, 0.2), Transform3D(basis, o + basis * Vector3(0, h * 0.5, -d * 0.5)), parent)
	elif kind < 0.86:
		# Stone hut, open at the front, with a tin roof sloping back
		var h := 2.5
		_box(Vector3(w, h, 0.4), stone, Transform3D(basis, o + basis * Vector3(0, h * 0.5, -d * 0.5)), parent)
		for s in [-1.0, 1.0]:
			_box(Vector3(0.4, h, d), stone, Transform3D(basis, o + basis * Vector3(s * w * 0.5, h * 0.5, 0)), parent)
		_box(Vector3(w + 0.5, 0.06, d + 0.8), roof_metal, Transform3D(basis * Basis(Vector3.RIGHT, -0.12), o + basis * Vector3(0, h + 0.15, 0.2)), parent)
		_box(Vector3(w - 0.4, 0.9, 0.5), planks, Transform3D(basis, o + basis * Vector3(0, 0.75, d * 0.5 - 0.3)), parent)
		_quad(Vector2(w - 0.4, 0.5), counter_mat, Transform3D(basis * Basis(Vector3.RIGHT, -PI / 2.0), o + basis * Vector3(0, 1.21, d * 0.5 - 0.3)), parent)
		_solid(Vector3(w, h, d), Transform3D(basis, o + basis * Vector3(0, h * 0.5, 0)), parent)
	else:
		# White canvas tent
		# Canvas tent: low walls under a ridge roof, the door flap rolled up at the front
		var tent := PrismMesh.new()
		tent.size = Vector3(w + 0.2, 1.1, d + 0.2)
		_box(Vector3(w, 1.3, d), canvas, Transform3D(basis, o + Vector3(0, 0.65, 0)), parent)
		_mesh(tent, canvas, Transform3D(basis, o + Vector3(0, 1.85, 0)), parent)
		_box(Vector3(1.0, 1.25, 0.04), _color(Color(0.12, 0.1, 0.08), 0.9), Transform3D(basis, o + basis * Vector3(0, 0.62, d * 0.5 + 0.01)), parent)
		_box(Vector3(1.1, 0.18, 0.2), canvas, Transform3D(basis, o + basis * Vector3(0, 1.3, d * 0.5 + 0.08)), parent)
		_solid(Vector3(w, 2.0, d), Transform3D(basis, o + Vector3(0, 1.0, 0)), parent)
	return true


## A slab with the given outline in X/Y, depth deep along Z and centered on it
func _extrude(outline: PackedVector2Array, depth: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tris := Geometry2D.triangulate_polygon(outline)
	for z in [depth * 0.5, -depth * 0.5]:
		for i in range(0, tris.size(), 3):
			var order := [0, 1, 2] if z > 0 else [0, 2, 1]
			for k in order:
				var p := outline[tris[i + k]]
				st.add_vertex(Vector3(p.x, p.y, z))
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i + 1) % outline.size()]
		for v in [Vector3(a.x, a.y, depth * 0.5), Vector3(a.x, a.y, -depth * 0.5), Vector3(b.x, b.y, depth * 0.5),
				Vector3(b.x, b.y, depth * 0.5), Vector3(a.x, a.y, -depth * 0.5), Vector3(b.x, b.y, -depth * 0.5)]:
			st.add_vertex(v)
	st.generate_normals()
	return st.commit()


## A transform standing on the ground at p, turned to yaw
func _on_ground(p: Vector3, yaw: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw), Vector3(p.x, _ground(Vector2(p.x, p.z)), p.z))


## Gas cylinders, crates of fruit, cardboard boxes and a bin beside a shop
func _shop_clutter(o: Vector3, basis: Basis, w: float, d: float) -> void:
	var s := 1.0 if rng.randf() < 0.5 else -1.0
	if rng.randf() < 0.6:
		gas.append(_on_ground(o + basis * Vector3(s * (w * 0.5 + 0.35), 0, d * 0.5 - 0.4), rng.randf() * TAU))
	if rng.randf() < 0.5:
		var at := o + basis * Vector3(-s * (w * 0.5 + 0.4), 0, d * 0.5 - 0.2)
		var t := _on_ground(at, rng.randf_range(-0.3, 0.3) + basis.get_euler().y)
		# A stack of one to three
		for k in rng.randi_range(1, 3):
			crates.append(Transform3D(t.basis.rotated(Vector3.UP, rng.randf_range(-0.15, 0.15)), t.origin + Vector3(0, k * 0.265, 0)))
	if rng.randf() < 0.5:
		var at := o + basis * Vector3(s * (w * 0.5 + 0.35), 0, -d * 0.3)
		var t := _on_ground(at, rng.randf() * TAU)
		boxes.append(t)
		if rng.randf() < 0.5:
			boxes.append(Transform3D(t.basis.rotated(Vector3.UP, 0.4), t.origin + Vector3(0, 0.34, 0)))
	if rng.randf() < 0.15:
		trash.append(_on_ground(o + basis * Vector3(-s * (w * 0.5 + 0.5), 0, d * 0.5 + 0.6), rng.randf() * TAU))
	# Rubbish bags dumped behind the stall
	if rng.randf() < 0.3:
		for k in rng.randi_range(1, 3):
			bags.append(_on_ground(o + basis * Vector3(rng.randf_range(-w, w) * 0.4, 0, -d * 0.5 - 0.5 - rng.randf() * 0.5), rng.randf() * TAU))


## Draws the stall clutter from the scanned models, hidden past a short distance
func _clutter() -> void:
	var root := Node3D.new()
	root.name = "Clutter"
	add_child(root)
	if crate_models.size():
		var split := [[], []]
		for i in crates.size():
			split[i % crate_models.size()].append(crates[i])
		for k in crate_models.size():
			ModelParts.scatter(root, ModelParts.load_parts(crate_models[k], 500), split[k], 20.0, 35.0, null, false)
	if gas_models.size():
		var split := [[], []]
		for i in gas.size():
			split[i % gas_models.size()].append(gas[i])
		for k in gas_models.size():
			ModelParts.scatter(root, ModelParts.load_parts(gas_models[k], 500), split[k], 40.0, 70.0, null, false)
	if box_model:
		ModelParts.scatter(root, ModelParts.load_parts(box_model, 200), boxes, 40.0, 70.0, null, false)
	if coffee_cart_model:
		ModelParts.scatter(root, ModelParts.load_parts(coffee_cart_model, 4000), carts, 40.0, 120.0)
		for t in carts:
			_solid(Vector3(1.5, 1.0, 0.8), Transform3D(t.basis, t.origin + Vector3(0, 0.5, 0)), root)
	if bag_model:
		ModelParts.scatter(root, ModelParts.load_parts(bag_model, 400), bags, 40.0, 60.0, null, false)
	if trash_model:
		ModelParts.scatter(root, ModelParts.load_parts(trash_model, 1500, ["metal_trash_can", "metal_trash_can_lid", "metal_trash_can_handle_left", "metal_trash_can_handle_right"]), trash, 40.0, 70.0, null, false)


## A small table with plastic chairs around it, in front of a shop
func _seating(at: Vector3, yaw: float, parent: Node3D) -> void:
	var basis := Basis(Vector3.UP, yaw)
	_box(Vector3(0.8, 0.05, 0.6), planks, Transform3D(basis, at + Vector3(0, 0.72, 0)), parent)
	_box(Vector3(0.6, 0.7, 0.4), planks, Transform3D(basis, at + Vector3(0, 0.35, 0)), parent)
	var red := rng.randf() < 0.6
	for k in rng.randi_range(2, 4):
		var a := yaw + k * PI * 0.5 + rng.randf_range(-0.3, 0.3)
		var p := at + Vector3(sin(a), 0, cos(a)) * 0.75
		p.y = _ground(Vector2(p.x, p.z))
		chairs.append([Transform3D(Basis(Vector3.UP, a + PI), p), red])


## Plastic monobloc chairs, red or white
func _chairs() -> void:
	if chairs.is_empty():
		return
	if chair_model:
		var parts: Array = ModelParts.load_parts(chair_model, 700)
		var red: BaseMaterial3D = parts[0][0].surface_get_material(0).duplicate()
		red.albedo_color = Color(0.85, 0.1, 0.08)
		var root := Node3D.new()
		root.name = "Chairs"
		add_child(root)
		for is_red in [true, false]:
			var list := []
			for c in chairs:
				if c[1] == is_red:
					list.append(c[0])
			ModelParts.scatter(root, parts, list, 40.0, 90.0, red if is_red else null)
		return
	var st := SurfaceTool.new()
	var part := func(size: Vector3, xform: Transform3D) -> void:
		var b := BoxMesh.new()
		b.size = size
		st.append_from(b, 0, xform)
	part.call(Vector3(0.46, 0.04, 0.44), Transform3D(Basis.IDENTITY, Vector3(0, 0.44, 0)))
	part.call(Vector3(0.46, 0.46, 0.04), Transform3D(Basis(Vector3.RIGHT, -0.18), Vector3(0, 0.7, -0.24)))
	for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		part.call(Vector3(0.04, 0.44, 0.04), Transform3D(Basis.IDENTITY, Vector3(c.x * 0.2, 0.22, c.y * 0.19)))
	for s in [-1.0, 1.0]:
		part.call(Vector3(0.04, 0.04, 0.42), Transform3D(Basis.IDENTITY, Vector3(s * 0.22, 0.64, 0)))
	var mesh := st.commit()
	for red in [true, false]:
		var list := chairs.filter(func(c): return c[1] == red)
		if list.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i][0])
		var mi := MultiMeshInstance3D.new()
		mi.name = "RedChairs" if red else "WhiteChairs"
		mi.multimesh = mm
		mi.material_override = _color(Color(0.7, 0.1, 0.08) if red else Color(0.92, 0.92, 0.9), 0.45)
		add_child(mi)


## Cars parked nose-in on both sides of the road, between it and the stalls, and in the open
## space behind the first row of stalls
func _car_park() -> void:
	if cars.is_empty():
		return
	var spots := []
	var along := _plaza_road()
	for side_sign in [-1.0, 1.0]:
		for row in [15.5, 29.0]:
			var last := Vector2(INF, INF)
			for spot in along:
				var dir: Vector2 = spot[1]
				var side: Vector2 = Vector2(-dir.y, dir.x) * side_sign
				var at: Vector2 = spot[0] + side * row
				if at.distance_to(last) < 2.9 or _plaza_r(at) > 0.95:
					continue
				last = at
				if terrain.ground_at(at.x, at.y).r < minf(row - 3.0, 24.0) or not _free(at, 1.6) or rng.randf() > parked:
					continue
				# Nobody parks across a steep bank
				if absf(_ground(at + side * 2.3) - _ground(at - side * 2.3)) > 1.2:
					continue
				spots.append([at, atan2(side.x, side.y) + rng.randf_range(-0.12, 0.12) + (PI if rng.randf() < 0.3 else 0.0)])
				_take(at, 1.4)
	# A line of cars parked along each edge of the road, between the stalls' canopies
	for side_sign in [-1.0, 1.0]:
		var last := Vector2(INF, INF)
		for spot in along:
			var dir: Vector2 = spot[1]
			var side: Vector2 = Vector2(-dir.y, dir.x) * side_sign
			var at: Vector2 = spot[0] + side * 5.3
			if at.distance_to(last) < 5.6 or _plaza_r(at) > 0.9:
				continue
			last = at
			if rng.randf() > parked * 0.7 or not _free(at, 1.3):
				continue
			spots.append([at, atan2(dir.x, dir.y) + (PI if side_sign > 0 else 0.0) + rng.randf_range(-0.05, 0.05)])
			_take(at + dir * 1.3, 1.2)
			_take(at - dir * 1.3, 1.2)
	# Each model once as a detailed mesh and once as a light one for the distance, one surface
	# per material, drawn as MultiMeshes in large cells
	var by_type := {}
	for s in spots:
		var k := rng.rand_weighted(car_weights) if car_weights.size() == cars.size() else rng.randi() % cars.size()
		if not by_type.has(k):
			by_type[k] = []
		by_type[k].append(s)
	var root := Node3D.new()
	root.name = "Cars"
	add_child(root)
	for k in by_type:
		var near := ModelParts.load_merged(cars[k], 3500, car_skip)
		var far := ModelParts.load_merged(cars[k], 800, car_skip)
		# Turn the model so its length runs along Z, scale it to the real car and stand it on Y = 0
		var box := near.get_aabb()
		var turn := Basis(Vector3.UP, PI / 2.0) if box.size.x > box.size.z else Basis.IDENTITY
		box = Transform3D(turn, Vector3.ZERO) * box
		var length: float = car_lengths[k] if k < car_lengths.size() else 4.5
		var fit := length / box.size.z
		var c := box.get_center()
		var to_car := Transform3D(Basis.from_scale(Vector3.ONE * fit), -Vector3(c.x, box.position.y, c.z) * fit) * Transform3D(turn, Vector3.ZERO)
		var transforms := []
		for s in by_type[k]:
			var at: Vector2 = s[0]
			transforms.append(Transform3D(_tilt(at) * Basis(Vector3.UP, s[1]), Vector3(at.x, _ground(at), at.y)))
			_solid(Vector3(box.size.x * fit, box.size.y * fit * 0.8, length), Transform3D(_tilt(at) * Basis(Vector3.UP, s[1]), Vector3(at.x, _ground(at) + box.size.y * fit * 0.4, at.y)), root)
		ModelParts.scatter(root, [[near, to_car]], transforms, 40.0, 45.0)
		ModelParts.scatter(root, [[far, to_car]], transforms, 40.0, 900.0, null, false, 45.0)


## One tractor with its nose to the slope at the east end, as in the video
func _park_tractor() -> void:
	if not tractor:
		return
	for t in 40:
		var at := Vector2(rng.randf_range(40.0, 80.0), rng.randf_range(-20.0, 15.0))
		if _plaza_r(at) > 0.9 or not _free(at, 2.6) or terrain.ground_at(at.x, at.y).r < 6.0:
			continue
		var model: Node3D = tractor.instantiate()
		model.transform = Transform3D(_tilt(at) * Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * 1.3), Vector3(at.x, _ground(at), at.y))
		add_child(model)
		_solid(Vector3(2.0, 2.0, 3.6), Transform3D(model.basis.orthonormalized(), model.position + Vector3(0, 1.0, 0)), self)
		_take(at, 2.4)
		return


## 125 cc motorbikes parked along the road edge, black with a red or blue tank
func _motorbikes() -> void:
	var along := _plaza_road()
	if along.is_empty():
		return
	var mesh := ArrayMesh.new()
	var st := SurfaceTool.new()
	var wheel := CylinderMesh.new()
	wheel.top_radius = 0.3
	wheel.bottom_radius = 0.3
	wheel.height = 0.09
	wheel.radial_segments = 12
	for z in [-0.65, 0.65]:
		st.append_from(wheel, 0, Transform3D(Basis(Vector3.FORWARD, PI / 2.0), Vector3(0, 0.3, z)))
	var part := func(size: Vector3, pos: Vector3, tilt := 0.0) -> void:
		var b := BoxMesh.new()
		b.size = size
		st.append_from(b, 0, Transform3D(Basis(Vector3.RIGHT, tilt), pos))
	# Frame, engine, long seat, front fork, handlebar and mirrors
	part.call(Vector3(0.1, 0.1, 1.0), Vector3(0, 0.5, -0.05), 0.15)
	part.call(Vector3(0.28, 0.3, 0.38), Vector3(0, 0.38, 0.05))
	part.call(Vector3(0.27, 0.1, 0.7), Vector3(0, 0.82, -0.3))
	for x in [-0.07, 0.07]:
		part.call(Vector3(0.035, 0.035, 0.75), Vector3(x, 0.62, 0.55), -1.15)
	part.call(Vector3(0.68, 0.035, 0.035), Vector3(0, 0.98, 0.5))
	for x in [-0.22, 0.22]:
		part.call(Vector3(0.015, 0.2, 0.015), Vector3(x, 1.08, 0.5))
		part.call(Vector3(0.09, 0.06, 0.02), Vector3(x, 1.18, 0.5))
	# Mudguards over both wheels
	part.call(Vector3(0.12, 0.03, 0.45), Vector3(0, 0.66, 0.68), 0.35)
	part.call(Vector3(0.12, 0.03, 0.5), Vector3(0, 0.66, -0.68), -0.35)
	st.commit(mesh)
	mesh.surface_set_material(0, _color(Color(0.08, 0.08, 0.09), 0.5))
	st.clear()
	# Painted tank and side covers
	part.call(Vector3(0.3, 0.2, 0.42), Vector3(0, 0.82, 0.18))
	part.call(Vector3(0.3, 0.22, 0.3), Vector3(0, 0.62, -0.28))
	part.call(Vector3(0.2, 0.18, 0.12), Vector3(0, 0.88, 0.56))
	st.commit(mesh)
	mesh.surface_set_material(1, _color(Color(0.65, 0.08, 0.06), 0.35))
	st.clear()
	# Chrome exhaust and headlight rim
	part.call(Vector3(0.08, 0.08, 0.7), Vector3(0.16, 0.28, -0.35), 0.1)
	part.call(Vector3(0.16, 0.16, 0.05), Vector3(0, 0.88, 0.63))
	st.commit(mesh)
	var chrome := _color(Color(0.85, 0.85, 0.85), 0.2)
	chrome.metallic = 0.9
	mesh.surface_set_material(2, chrome)
	var transforms: Array[Transform3D] = []
	var tries := 0
	while transforms.size() < motorbikes and tries < 400:
		tries += 1
		var spot: Array = along[rng.randi() % along.size()]
		var dir: Vector2 = spot[1]
		var side := Vector2(-dir.y, dir.x) * (1.0 if rng.randf() < 0.5 else -1.0)
		var at: Vector2 = spot[0] + side * rng.randf_range(5.3, 5.8) + dir * rng.randf_range(-1.0, 1.0)
		if not _free(at, 0.7):
			continue
		_take(at, 0.6)
		var yaw := atan2(dir.x, dir.y) + rng.randf_range(-0.3, 0.3) + (PI if rng.randf() < 0.5 else 0.0)
		# Leaning a little on the side stand
		transforms.append(Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, 0.12), Vector3(at.x, _ground(at), at.y)))
	if motorbike_model:
		# The model turned to run along Z, 1.95 m long, wheels on Y = 0
		var bike := ModelParts.load_merged(motorbike_model, 4000)
		var box := bike.get_aabb()
		var turn := Basis(Vector3.UP, PI / 2.0) if box.size.x > box.size.z else Basis.IDENTITY
		box = Transform3D(turn, Vector3.ZERO) * box
		var fit := 1.95 / box.size.z
		var c := box.get_center()
		var to_bike := Transform3D(Basis.from_scale(Vector3.ONE * fit), -Vector3(c.x, box.position.y, c.z) * fit) * Transform3D(turn, Vector3.ZERO)
		var root := Node3D.new()
		root.name = "Motorbikes"
		add_child(root)
		ModelParts.scatter(root, [[bike, to_bike]], transforms, 120.0, 150.0)
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
	var mi := MultiMeshInstance3D.new()
	mi.name = "Motorbikes"
	mi.multimesh = mm
	add_child(mi)


## Concrete barriers along the drop side of the road just outside the parking area
func _barriers() -> void:
	if not barrier_model:
		return
	var spots := []
	var last := Vector3(INF, INF, INF)
	for i in range(1, road.size() - 1):
		var p := Vector2(road[i].x, road[i].z)
		var r := _plaza_r(p)
		if r < 1.08 or r > 2.6 or p.length() > 320.0:
			continue
		var dir := Vector2(road[i + 1].x - road[i - 1].x, road[i + 1].z - road[i - 1].z).normalized()
		var side := Vector2(-dir.y, dir.x)
		if _ground(p + side * 8.0) > _ground(p - side * 8.0):
			side = -side
		var at := p + side * 4.7
		if _ground(p) - _ground(p + side * 9.0) < 1.0:
			continue
		var pos := Vector3(at.x, _ground(at), at.y)
		if pos.distance_to(last) < 1.7:
			continue
		last = pos
		spots.append(Transform3D(Basis(Vector3.UP, atan2(dir.x, dir.y) + PI / 2.0), pos))
	var root := Node3D.new()
	root.name = "Barriers"
	add_child(root)
	ModelParts.scatter(root, ModelParts.load_parts(barrier_model, 400), spots, 60.0, 400.0)
	for t in spots:
		_solid(Vector3(1.55, 0.8, 0.6), Transform3D(t.basis, t.origin + Vector3(0, 0.4, 0)), root)


## Electric poles along the road, zigzagging from side to side, with sagging wires between them
## and to the buildings
func _wires() -> void:
	var along := _plaza_road()
	if along.is_empty():
		return
	var root := Node3D.new()
	root.name = "Wires"
	add_child(root)
	var pole := CylinderMesh.new()
	pole.top_radius = 0.1
	pole.bottom_radius = 0.14
	pole.height = 8.5
	pole.radial_segments = 6
	var kit := []
	if pole_model:
		# The kit's tallest pole stretched to 8.7 m, a crossarm near the top with insulators and a cap
		var by_name := {}
		for part in ModelParts.load_parts(pole_model, 1200, ["pole_large", "support_large_01", "insulators_large", "cap"]):
			by_name[part[2]] = part[0]
		kit = [[by_name.pole_large, Transform3D(Basis.IDENTITY.scaled(Vector3(2.2, 1.25, 2.2)), Vector3.ZERO)],
			[by_name.support_large_01, Transform3D(Basis.IDENTITY.scaled(Vector3(1.4, 1.4, 1.4)), Vector3(0, 8.3, 0))],
			[by_name.insulators_large, Transform3D(Basis.IDENTITY.scaled(Vector3(1.4, 1.4, 1.4)), Vector3(0, 8.6, -0.25))],
			[by_name.cap, Transform3D(Basis.IDENTITY.scaled(Vector3(1.6, 1.6, 1.6)), Vector3(0, 8.75, 0))]]
	var pole_spots := []
	var tops := []
	var last := Vector2(INF, INF)
	var side_sign := 1.0
	for spot in along:
		var p: Vector2 = spot[0]
		if p.distance_to(last) < 40.0:
			continue
		var dir: Vector2 = spot[1]
		var at: Vector2 = p + Vector2(-dir.y, dir.x) * side_sign * 5.0
		if not _free(at, 0.4):
			continue
		last = p
		side_sign = -side_sign
		var y := _ground(at)
		if kit.is_empty():
			_mesh(pole, concrete, Transform3D(Basis.IDENTITY, Vector3(at.x, y + 4.25, at.y)), root)
			_box(Vector3(1.6, 0.1, 0.1), steel, Transform3D(Basis(Vector3.UP, atan2(dir.x, dir.y) + PI / 2.0), Vector3(at.x, y + 8.2, at.y)), root)
		else:
			# Crossarm across the road, along the wires
			pole_spots.append(Transform3D(Basis(Vector3.UP, atan2(dir.x, dir.y) + PI / 2.0), Vector3(at.x, y - 0.3, at.y)))
		_take(at, 0.4)
		tops.append([Vector3(at.x, y + 8.45, at.y), Vector3(dir.x, 0, dir.y).cross(Vector3.UP)])
	if not kit.is_empty():
		ModelParts.scatter(root, kit, pole_spots, 400.0, 0.0)
		for t in pole_spots:
			_solid(Vector3(0.35, 8.0, 0.35), Transform3D(Basis.IDENTITY, t.origin + Vector3(0, 4.0, 0)), root)
	for i in range(1, tops.size()):
		for k in [-0.7, 0.0, 0.7]:
			var a: Vector3 = tops[i - 1][0] + tops[i - 1][1] * k
			var b: Vector3 = tops[i][0] + tops[i][1] * k
			_cable(a, b, 0.9, cables)
	# Service drops to the nearest stalls
	for t in tops:
		for k in 2:
			var a: Vector3 = t[0]
			var to := Vector3(a.x + rng.randf_range(-14, 14), a.y - 5.0, a.z + rng.randf_range(-14, 14))
			to.y = _ground(Vector2(to.x, to.z)) + 2.6
			_cable(a, to, 0.4, cables, 0.015)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var bar := BoxMesh.new()
	bar.size = Vector3.ONE
	mm.mesh = bar
	mm.instance_count = cables.size()
	for i in cables.size():
		mm.set_instance_transform(i, cables[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = _color(Color(0.05, 0.05, 0.05), 0.6)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	_merge(root)
