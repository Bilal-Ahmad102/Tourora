@tool
class_name BabusarRides
extends Node3D

## The fairground on the shoulder south of the parking area, after the walk-around video: a dry
## stone platform with a small Ferris wheel, a pirate ship swing and a kiddie carousel, two steel
## towers with stairs where the ziplines start, tall striped masts, ticket booths and a timber
## deck for the zipline bicycle. The wheel turns, the ship swings and the carousel spins.

@export var props: BabusarProps
@export var center := Vector2(45, 64)
## Turn of the whole fairground, radians
@export var yaw := 0.0
@export var wheel_speed := 0.22
@export var ship_swing := 0.75
@export var carousel_speed := 0.7
## Wooden tables set out along the viewpoint walls
@export var picnic_table: PackedScene

var top := 0.0
var frame_basis := Basis.IDENTITY
var wheel: Node3D
var gondolas: Array[Node3D] = []
var ship: Node3D
var carousel: Node3D
var time := 0.0
var bars := {}


func _ready() -> void:
	if not props or not props.terrain or not props.terrain.meta:
		return
	frame_basis = Basis(Vector3.UP, yaw)
	var still := Node3D.new()
	still.name = "Static"
	add_child(still)
	_platform(still)
	_ferris_wheel(Vector3(-9, 0, -1.5), still)
	_pirate_ship(Vector3(5, 0, -1.5), still)
	_carousel(Vector3(-1, 0, 5.5), still)
	_booth(Vector3(12.5, 0, 6.0), Color(0.95, 0.75, 0.1), still)
	_booth(Vector3(-13.5, 0, 6.0), Color(0.95, 0.5, 0.1), still)
	var a := _launch_tower(Vector3(18.5, 0, -2), 18.0, Color(0.7, 0.12, 0.1), still)
	var b := _launch_tower(Vector3(-19, 0, 3), 14.0, Color(0.15, 0.3, 0.7), still)
	_mast(Vector3(22, 0, -11), 21.0, true, still)
	_mast(Vector3(21, 0, 9), 17.0, false, still)
	_mast(Vector3(-23, 0, -9), 15.0, true, still)
	var cables: Array[Transform3D] = []
	# Ziplines run from the tower tops far down the slope to the south
	_zipline(a, _world(Vector3(-40, 0, 260)), cables)
	_zipline(b, _world(Vector3(55, 0, 240)), cables)
	_bike_deck(Vector3(-17, 0, 12), cables, still)
	_walls(still)
	if picnic_table:
		var tables := []
		for local in [Vector3(-44, 0, 13), Vector3(-34, 0, 15), Vector3(36, 0, 11)]:
			var p := _world(local)
			tables.append(Transform3D(frame_basis * Basis(Vector3.UP, 0.1 * local.x), p))
			props._solid(Vector3(2.2, 0.75, 3.0), Transform3D(frame_basis * Basis(Vector3.UP, 0.1 * local.x), p + Vector3(0, 0.37, 0)), still)
		ModelParts.scatter(self, ModelParts.load_parts(picnic_table, 3000), tables, 200.0, 150.0)
	_bars_mesh(cables, props._color(Color(0.08, 0.08, 0.08), 0.5), self, false)
	for mat in bars:
		_bars_mesh(bars[mat], mat, still, true)
	props._merge(still)


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or not wheel:
		return
	time += delta
	wheel.rotation.z += delta * wheel_speed
	for i in gondolas.size():
		var a := wheel.rotation.z + TAU * i / gondolas.size()
		gondolas[i].position = Vector3(cos(a), sin(a), 0) * 5.0 + Vector3(0, -0.85, 0)
	ship.rotation.z = ship_swing * sin(time * 1.15)
	carousel.rotation.y += delta * carousel_speed


## A point on the platform, from local coordinates (Y up from the platform top)
func _at(local: Vector3) -> Vector3:
	return Vector3(center.x, top, center.y) + frame_basis * local


## A point on the ground, from local XZ
func _world(local: Vector3) -> Vector3:
	var p := Vector3(center.x, 0, center.y) + frame_basis * local
	p.y = props._ground(Vector2(p.x, p.z)) + local.y
	return p


func _bar(a: Vector3, b: Vector3, t: float, mat: Material) -> void:
	if not bars.has(mat):
		bars[mat] = [] as Array[Transform3D]
	bars[mat].append(props._bar(a, b, t))


func _bars_mesh(list: Array[Transform3D], mat: Material, parent: Node3D, shadow: bool) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	mm.mesh = box
	mm.instance_count = list.size()
	for i in list.size():
		mm.set_instance_transform(i, list[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


## Dry stone platform, level with the highest ground under it, with steps on the side facing
## the parking area
func _platform(parent: Node3D) -> void:
	var size := Vector2(32, 20)
	top = props._top(center, size * 0.5, yaw) + 0.6
	var bottom := props._base(center, size * 0.5, yaw) - 0.5
	var h := top - bottom
	var xform := Transform3D(frame_basis, Vector3(center.x, bottom + h * 0.5, center.y))
	props._box(Vector3(size.x, h, size.y), props.stone_wall, xform, parent)
	props._solid(Vector3(size.x, h, size.y), xform, parent)
	# Gravel on top
	# Old concrete, dusty and darkened by boots
	var floor_mat: Material = props.concrete
	if props.concrete is BaseMaterial3D:
		floor_mat = props.concrete.duplicate()
		floor_mat.albedo_color = Color(0.6, 0.57, 0.53)
	props._box(Vector3(size.x - 0.4, 0.04, size.y - 0.4), floor_mat, Transform3D(frame_basis, _at(Vector3(0, 0.02, 0))), parent)
	var n := ceili(h / 0.25)
	for k in n:
		var local := Vector3(0, 0, -size.y * 0.5 - 0.2 - k * 0.32)
		var p := _at(local)
		var y_top := top - (k + 1) * 0.25
		var g := props._ground(Vector2(p.x, p.z)) - 0.3
		if y_top < g:
			break
		var step := Transform3D(frame_basis, Vector3(p.x, (y_top + 0.25 + g) * 0.5, p.z))
		props._box(Vector3(3.0, y_top - g + 0.25, 0.34), props.stone_wall, step, parent)
		props._solid(Vector3(3.0, y_top - g + 0.25, 0.34), step, parent)
	props._take(center, 18.0)


## Small Ferris wheel on an A-frame, ten open gondolas that stay level as it turns
func _ferris_wheel(at: Vector3, parent: Node3D) -> void:
	var white := props._color(Color(0.92, 0.92, 0.9), 0.5)
	var red := props._color(Color(0.8, 0.1, 0.1), 0.5)
	var axle := at + Vector3(0, 6.3, 0)
	for z in [-1.3, 1.3]:
		for x in [-2.6, 2.6]:
			_bar(_at(at + Vector3(x, 0, z * 1.4)), _at(axle + Vector3(0, 0, z)), 0.18, white)
	_bar(_at(axle + Vector3(0, 0, -1.4)), _at(axle + Vector3(0, 0, 1.4)), 0.25, red)
	props._solid(Vector3(5.5, 1.0, 3.6), Transform3D(frame_basis, _at(at + Vector3(0, 0.5, 0))), parent)
	wheel = Node3D.new()
	wheel.name = "FerrisWheel"
	wheel.transform = Transform3D(frame_basis, _at(axle))
	add_child(wheel)
	var rim: Array[Transform3D] = []
	var spokes: Array[Transform3D] = []
	var segments := 24
	for i in segments:
		var a0 := TAU * i / segments
		var a1 := TAU * (i + 1) / segments
		for z in [-0.9, 0.9]:
			rim.append(props._bar(Vector3(cos(a0), sin(a0), 0) * 5.0 + Vector3(0, 0, z), Vector3(cos(a1), sin(a1), 0) * 5.0 + Vector3(0, 0, z), 0.12))
			if i % 2 == 0:
				spokes.append(props._bar(Vector3(0, 0, z * 0.5), Vector3(cos(a0), sin(a0), 0) * 5.0 + Vector3(0, 0, z), 0.06))
		if i % 2 == 0:
			spokes.append(props._bar(Vector3(cos(a0), sin(a0), 0) * 5.0 + Vector3(0, 0, -0.9), Vector3(cos(a0), sin(a0), 0) * 5.0 + Vector3(0, 0, 0.9), 0.07))
	_bars_mesh(rim, red, wheel, true)
	_bars_mesh(spokes, white, wheel, true)
	var holder := Node3D.new()
	holder.transform = wheel.transform
	add_child(holder)
	var colors := [Color(0.9, 0.2, 0.2), Color(0.2, 0.5, 0.9), Color(0.95, 0.8, 0.1), Color(0.2, 0.7, 0.3), Color(0.9, 0.4, 0.7)]
	for i in 10:
		var g := Node3D.new()
		holder.add_child(g)
		var paint: Material = props._color(colors[i % colors.size()], 0.5)
		props._box(Vector3(1.0, 0.08, 1.2), paint, Transform3D(Basis.IDENTITY, Vector3(0, -0.7, 0)), g)
		props._box(Vector3(1.0, 0.45, 0.06), paint, Transform3D(Basis.IDENTITY, Vector3(0, -0.45, 0.6)), g)
		props._box(Vector3(1.0, 0.45, 0.06), paint, Transform3D(Basis.IDENTITY, Vector3(0, -0.45, -0.6)), g)
		# Corner posts, a four-sided roof and a bench, hanging from its pin on the rim
		for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			props._box(Vector3(0.04, 0.95, 0.04), white, Transform3D(Basis.IDENTITY, Vector3(c.x * 0.48, -0.25, c.y * 0.58)), g)
		var roof := CylinderMesh.new()
		roof.top_radius = 0.05
		roof.bottom_radius = 0.85
		roof.height = 0.35
		roof.radial_segments = 4
		props._mesh(roof, paint, Transform3D(Basis(Vector3.UP, PI / 4.0).scaled(Vector3(0.85, 1, 1.0)), Vector3(0, 0.38, 0)), g)
		props._box(Vector3(0.9, 0.06, 0.3), white, Transform3D(Basis.IDENTITY, Vector3(0, -0.4, 0.35)), g)
		props._box(Vector3(0.9, 0.06, 0.3), white, Transform3D(Basis.IDENTITY, Vector3(0, -0.4, -0.35)), g)
		props._box(Vector3(0.05, 0.4, 0.05), white, Transform3D(Basis.IDENTITY, Vector3(0, 0.65, 0)), g)
		var a := TAU * i / 10
		g.position = Vector3(cos(a), sin(a), 0) * 5.0 + Vector3(0, -0.85, 0)
		props._merge(g)
		gondolas.append(g)


## Pirate ship swing: a painted hull on two arms from a red beam on blue legs
func _pirate_ship(at: Vector3, parent: Node3D) -> void:
	var blue := props._color(Color(0.15, 0.35, 0.75), 0.5)
	var red := props._color(Color(0.8, 0.12, 0.12), 0.5)
	var pivot := at + Vector3(0, 8.0, 0)
	for z in [-1.0, 1.0]:
		for x in [-3.2, 3.2]:
			_bar(_at(at + Vector3(x, 0, z * 1.8)), _at(pivot + Vector3(0, 0, z * 1.6)), 0.22, blue)
	_bar(_at(pivot + Vector3(0, 0, -1.9)), _at(pivot + Vector3(0, 0, 1.9)), 0.3, red)
	for x in [-3.4, 3.4]:
		props._box(Vector3(0.9, 0.5, 4.2), props.concrete, Transform3D(frame_basis, _at(at + Vector3(x, 0.25, 0))), parent)
	ship = Node3D.new()
	ship.name = "PirateShip"
	ship.transform = Transform3D(frame_basis, _at(pivot))
	add_child(ship)
	var hull_y := -6.2
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.roughness = 0.45
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	props._mesh(_hull_mesh(), paint, Transform3D(Basis.IDENTITY, Vector3(0, hull_y, 0)), ship)
	# Benches across the hull and a short mast
	for k in 5:
		var x := (k - 2) * 1.2
		props._box(Vector3(0.35, 0.08, 1.9 - absf(x) * 0.15), props.planks, Transform3D(Basis.IDENTITY, Vector3(x, hull_y - 0.05 + absf(x) * 0.05, 0)), ship)
	props._box(Vector3(0.12, 2.4, 0.12), red, Transform3D(Basis.IDENTITY, Vector3(0, hull_y + 1.2, 0)), ship)
	props._box(Vector3(0.03, 0.7, 1.0), props._color(Color(0.95, 0.95, 0.9), 0.8), Transform3D(Basis.IDENTITY, Vector3(0.1, hull_y + 1.9, 0.5)), ship)
	for z in [-1.0, 1.0]:
		for x in [-1.6, 1.6]:
			var arm := props._bar(Vector3(0, 0, z * 1.4), Vector3(x, hull_y + 0.5, z * 1.0), 0.14)
			props._mesh(_unit_box(), red, arm, ship)
	props._merge(ship)


## A boat hull 7.6 m long, raised at both ends, painted yellow above a black band and green
## below, open at the top
func _hull_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var yellow := Color(0.95, 0.72, 0.1)
	var black := Color(0.05, 0.05, 0.05)
	var green := Color(0.1, 0.45, 0.28)
	var sections := []
	var n := 16
	for i in n + 1:
		var u := float(i) / n * 2.0 - 1.0
		var half := 1.15 * (1.0 - pow(absf(u), 3.0) * 0.8)
		var bottom := -0.7 + 1.3 * pow(absf(u), 4.0)
		var top := 0.45 + 1.0 * pow(absf(u), 3.0)
		var mid := lerpf(top, bottom, 0.45)
		sections.append([
			[Vector3(u * 3.8, top, -half), yellow], [Vector3(u * 3.8, mid + 0.12, -half * 0.97), yellow],
			[Vector3(u * 3.8, mid - 0.05, -half * 0.94), black], [Vector3(u * 3.8, bottom + 0.15, -half * 0.6), green],
			[Vector3(u * 3.8, bottom, 0), green], [Vector3(u * 3.8, bottom + 0.15, half * 0.6), green],
			[Vector3(u * 3.8, mid - 0.05, half * 0.94), black], [Vector3(u * 3.8, mid + 0.12, half * 0.97), yellow],
			[Vector3(u * 3.8, top, half), yellow]])
	for i in n:
		for k in 8:
			var quad := [sections[i][k], sections[i + 1][k], sections[i + 1][k + 1], sections[i][k + 1]]
			for idx in [0, 1, 2, 0, 2, 3]:
				st.set_color(quad[idx][1])
				st.add_vertex(quad[idx][0])
	st.generate_normals()
	return st.commit()


func _unit_box() -> BoxMesh:
	var b := BoxMesh.new()
	b.size = Vector3.ONE
	return b


## Kiddie carousel: horses and little cars on a turning disc under a striped roof
func _carousel(at: Vector3, parent: Node3D) -> void:
	carousel = Node3D.new()
	carousel.name = "Carousel"
	carousel.transform = Transform3D(frame_basis, _at(at))
	add_child(carousel)
	var disc := CylinderMesh.new()
	disc.top_radius = 2.6
	disc.bottom_radius = 2.6
	disc.height = 0.35
	disc.radial_segments = 20
	props._mesh(disc, props._color(Color(0.85, 0.25, 0.55), 0.5), Transform3D(Basis.IDENTITY, Vector3(0, 0.18, 0)), carousel)
	var striped := StandardMaterial3D.new()
	striped.vertex_color_use_as_albedo = true
	striped.roughness = 0.6
	striped.cull_mode = BaseMaterial3D.CULL_DISABLED
	props._mesh(_canopy_mesh(), striped, Transform3D(Basis.IDENTITY, Vector3(0, 2.6, 0)), carousel)
	props._box(Vector3(0.15, 2.6, 0.15), props.steel, Transform3D(Basis.IDENTITY, Vector3(0, 1.5, 0)), carousel)
	var white := props._color(Color(0.95, 0.95, 0.93), 0.4)
	for i in 6:
		var a := TAU * i / 6
		var p := Vector3(cos(a), 0, sin(a)) * 1.9
		var face := Basis(Vector3.UP, -a)
		if i % 2 == 0:
			# Horse on a pole: body, neck, head, legs, a red saddle
			props._box(Vector3(0.26, 0.34, 0.8), white, Transform3D(face, p + Vector3(0, 1.0, 0)), carousel)
			props._box(Vector3(0.18, 0.45, 0.2), white, Transform3D(face * Basis(Vector3.RIGHT, 0.5), p + face * Vector3(0, 1.32, 0.38)), carousel)
			props._box(Vector3(0.16, 0.18, 0.38), white, Transform3D(face * Basis(Vector3.RIGHT, -0.3), p + face * Vector3(0, 1.55, 0.58)), carousel)
			for leg in [Vector2(-0.08, -0.3), Vector2(0.08, -0.3), Vector2(-0.08, 0.3), Vector2(0.08, 0.3)]:
				props._box(Vector3(0.07, 0.5, 0.07), white, Transform3D(face * Basis(Vector3.RIGHT, 0.35 * signf(leg.y)), p + face * Vector3(leg.x, 0.68, leg.y)), carousel)
			props._box(Vector3(0.3, 0.06, 0.3), props._color(Color(0.8, 0.1, 0.1), 0.5), Transform3D(face, p + Vector3(0, 1.2, 0)), carousel)
			props._box(Vector3(0.05, 2.3, 0.05), props.steel, Transform3D(Basis.IDENTITY, p + Vector3(0, 1.5, 0)), carousel)
		else:
			props._box(Vector3(0.75, 0.5, 1.0), props._color([Color(0.9, 0.15, 0.1), Color(0.2, 0.45, 0.9), Color(0.25, 0.75, 0.3)][i / 2], 0.4), Transform3D(face, p + Vector3(0, 0.6, 0)), carousel)
	props._merge(carousel)
	props._solid(Vector3(5.2, 0.4, 5.2), Transform3D(frame_basis, _at(at + Vector3(0, 0.2, 0))), parent)


## The carousel roof: a low cone in red and white segments with a scalloped valance
func _canopy_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 16
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var c := Color(0.85, 0.1, 0.12) if i % 2 == 0 else Color(0.97, 0.95, 0.9)
		var r := 2.9
		var tip := Vector3(0, 0.9, 0)
		var e0 := Vector3(cos(a0) * r, 0, sin(a0) * r)
		var e1 := Vector3(cos(a1) * r, 0, sin(a1) * r)
		for v in [tip, e1, e0, e0, e1, e1 - Vector3(0, 0.35, 0), e0, e1 - Vector3(0, 0.35, 0), e0 - Vector3(0, 0.35, 0)]:
			st.set_color(c if v.y > -0.1 else Color(0.95, 0.8, 0.15))
			st.add_vertex(v)
	st.generate_normals()
	return st.commit()


## A small timber ticket booth painted bright
func _booth(at: Vector3, color: Color, parent: Node3D) -> void:
	var paint := props._color(color, 0.6)
	props._box(Vector3(1.5, 2.2, 1.5), paint, Transform3D(frame_basis, _at(at + Vector3(0, 1.1, 0))), parent)
	props._box(Vector3(1.8, 0.12, 1.8), props._color(Color(0.75, 0.15, 0.1), 0.6), Transform3D(frame_basis, _at(at + Vector3(0, 2.26, 0))), parent)
	props._box(Vector3(0.8, 0.6, 0.05), props._color(Color(0.1, 0.1, 0.12), 0.2), Transform3D(frame_basis, _at(at + Vector3(0, 1.4, -0.76))), parent)
	props._solid(Vector3(1.5, 2.2, 1.5), Transform3D(frame_basis, _at(at + Vector3(0, 1.1, 0))), parent)


## A square steel tower with a zigzag stair up one face and a railed deck on top, standing on
## the ground beside the platform. Returns the middle of the deck.
func _launch_tower(at: Vector3, height: float, color: Color, parent: Node3D) -> Vector3:
	var paint := props._color(color, 0.5)
	var rail := props._color(Color(0.9, 0.9, 0.9), 0.5)
	var base := _world(at)
	var w := 1.6
	var corners := [Vector3(-w, 0, -w), Vector3(w, 0, -w), Vector3(w, 0, w), Vector3(-w, 0, w)]
	var levels := int(height / 2.5)
	for c in corners:
		_bar(base + frame_basis * c + Vector3(0, -0.5, 0), base + frame_basis * c + Vector3(0, height, 0), 0.16, paint)
	for l in range(1, levels + 1):
		var y := height * l / levels
		for k in 4:
			var a: Vector3 = base + frame_basis * corners[k] + Vector3(0, y, 0)
			var b: Vector3 = base + frame_basis * corners[(k + 1) % 4] + Vector3(0, y, 0)
			_bar(a, b, 0.09, paint)
			_bar(a, b - Vector3(0, height / levels, 0), 0.05, paint)
	# Stair flights back and forth up the outside of the east face
	for l in levels:
		var y0 := height * l / levels
		var y1 := height * (l + 1) / levels
		var z0 := -w if l % 2 == 0 else w
		var a := base + frame_basis * Vector3(w + 0.6, y0, z0)
		var b := base + frame_basis * Vector3(w + 0.6, y1, -z0)
		_bar(a, b, 0.7, props.steel)
		_bar(a + Vector3(0, 0.9, 0) + frame_basis * Vector3(0.4, 0, 0), b + Vector3(0, 0.9, 0) + frame_basis * Vector3(0.4, 0, 0), 0.05, rail)
	var deck := base + Vector3(0, height, 0)
	props._box(Vector3(w * 2 + 1.0, 0.15, w * 2 + 1.0), props.planks, Transform3D(frame_basis, deck), parent)
	for k in 4:
		var a: Vector3 = deck + frame_basis * (corners[k] * 1.3) + Vector3(0, 1.1, 0)
		var b: Vector3 = deck + frame_basis * (corners[(k + 1) % 4] * 1.3) + Vector3(0, 1.1, 0)
		_bar(a, b, 0.06, rail)
		_bar(a - Vector3(0, 1.1, 0), a, 0.06, rail)
	props._flag(deck + frame_basis * Vector3(-w, 0.1, -w), 0.6, parent, true)
	props._solid(Vector3(w * 2, 2.0, w * 2), Transform3D(frame_basis, base + Vector3(0, 1.0, 0)), parent)
	props._take(Vector2(base.x, base.z), 3.0)
	return deck + Vector3(0, 1.2, 0)


## A tall thin mast held up by guy wires, red and white bands or plain blue
func _mast(at: Vector3, height: float, striped: bool, parent: Node3D) -> void:
	var base := _world(at)
	var red := props._color(Color(0.8, 0.1, 0.1), 0.5)
	var white := props._color(Color(0.93, 0.93, 0.93), 0.5)
	var blue := props._color(Color(0.15, 0.35, 0.8), 0.5)
	var bands := int(height / 1.5)
	for k in bands:
		var mat: Material = (red if k % 2 == 0 else white) if striped else blue
		_bar(base + Vector3(0, height * k / bands, 0), base + Vector3(0, height * (k + 1) / bands, 0), 0.22, mat)
	var wire := props._color(Color(0.1, 0.1, 0.1), 0.5)
	for k in 3:
		var a := TAU * k / 3 + 0.4
		var g := base + Vector3(cos(a), 0, sin(a)) * height * 0.45
		g.y = props._ground(Vector2(g.x, g.z))
		_bar(base + Vector3(0, height * 0.8, 0), g, 0.02, wire)
	props._take(Vector2(base.x, base.z), 0.5)


## A zipline from a tower deck to a post far down the slope, with an empty trolley and harness
func _zipline(from: Vector3, to: Vector3, cables: Array[Transform3D]) -> void:
	var post := to + Vector3(0, 2.5, 0)
	_bar(to, post, 0.25, props._color(Color(0.5, 0.35, 0.2), 0.8))
	props._cable(from, post, from.distance_to(post) * 0.03, cables, 0.03)
	var t := 0.08
	var p := from.lerp(post, t) - Vector3(0, from.distance_to(post) * 0.03 * 4.0 * t * (1.0 - t), 0)
	var dark := props._color(Color(0.15, 0.15, 0.15), 0.5)
	_bar(p, p - Vector3(0, 0.3, 0), 0.2, dark)
	_bar(p - Vector3(0, 0.3, 0.2), p - Vector3(0, 1.5, 0.05), 0.03, dark)
	_bar(p - Vector3(0, 0.3, -0.2), p - Vector3(0, 1.5, -0.05), 0.03, dark)


## The timber deck where riders start on the zipline bicycle, with a bicycle on its rail
func _bike_deck(at: Vector3, cables: Array[Transform3D], parent: Node3D) -> void:
	var base := _world(at)
	var h := 4.0
	var wood := props.planks
	for c in [Vector2(-1.5, -1.2), Vector2(1.5, -1.2), Vector2(-1.5, 1.2), Vector2(1.5, 1.2)]:
		_bar(base + frame_basis * Vector3(c.x, -0.3, c.y), base + frame_basis * Vector3(c.x, h + 1.1, c.y), 0.14, wood)
	props._box(Vector3(3.2, 0.12, 2.6), wood, Transform3D(frame_basis, base + Vector3(0, h, 0)), parent)
	for z in [-1.2, 1.2]:
		_bar(base + frame_basis * Vector3(-1.5, h + 1.1, z), base + frame_basis * Vector3(1.5, h + 1.1, z), 0.08, wood)
	_bar(base + frame_basis * Vector3(-1.5, h + 1.1, -1.2), base + frame_basis * Vector3(-1.5, h + 1.1, 1.2), 0.08, wood)
	# Ladder up the back
	_bar(base + frame_basis * Vector3(-1.9, 0, -0.4), base + frame_basis * Vector3(-1.6, h, -0.4), 0.06, wood)
	_bar(base + frame_basis * Vector3(-1.9, 0, 0.4), base + frame_basis * Vector3(-1.6, h, 0.4), 0.06, wood)
	for k in int(h / 0.35):
		var y := k * 0.35 + 0.3
		var x := -1.9 + 0.3 * y / h
		_bar(base + frame_basis * Vector3(x, y, -0.4), base + frame_basis * Vector3(x, y, 0.4), 0.04, wood)
	# Its cable runs out over the slope
	var start := base + frame_basis * Vector3(1.0, h + 2.6, 0)
	var end := _world(Vector3(at.x + 30, 0, at.z + 160)) + Vector3(0, 3.0, 0)
	props._cable(start, end, 3.0, cables, 0.03)
	_bar(start - Vector3(0, 0.1, 0), base + frame_basis * Vector3(1.0, h, 0), 0.12, props.steel)
	# A bicycle waiting on the deck
	var frame := props._color(Color(0.45, 0.08, 0.1), 0.4)
	var tire := props._color(Color(0.05, 0.05, 0.05), 0.7)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.3
	ring.outer_radius = 0.35
	ring.rings = 16
	ring.ring_segments = 6
	var bike := base + Vector3(0, h + 0.06, 0)
	for x in [-0.55, 0.55]:
		props._mesh(ring, tire, Transform3D(frame_basis * Basis(Vector3.RIGHT, PI / 2.0), bike + frame_basis * Vector3(x, 0.35, 0)), parent)
	var seat := bike + frame_basis * Vector3(-0.2, 0.95, 0)
	var head := bike + frame_basis * Vector3(0.4, 1.0, 0)
	var crank := bike + frame_basis * Vector3(0, 0.35, 0)
	for pair in [[bike + frame_basis * Vector3(-0.55, 0.35, 0), crank], [crank, seat], [seat, head], [crank, head], [head, bike + frame_basis * Vector3(0.55, 0.35, 0)], [seat, bike + frame_basis * Vector3(-0.55, 0.35, 0)]]:
		_bar(pair[0], pair[1], 0.05, frame)
	_bar(head + frame_basis * Vector3(0, 0.1, -0.3), head + frame_basis * Vector3(0, 0.1, 0.3), 0.04, tire)
	props._solid(Vector3(3.2, 0.2, 2.6), Transform3D(frame_basis, base + Vector3(0, h, 0)), parent)
	props._take(Vector2(base.x, base.z), 2.5)


## Low dry stone walls along the platform's open sides and the edge of the shoulder beyond it,
## where people stand to look down into the valley
func _walls(parent: Node3D) -> void:
	var runs := [
		[Vector3(-16, 0, 10), Vector3(16, 0, 10)],
		[Vector3(16, 0, 10), Vector3(16, 0, -10)],
		[Vector3(-50, 0, 18), Vector3(-26, 0, 22)],
		[Vector3(-26, 0, 22), Vector3(-20, 0, 30)],
		[Vector3(26, 0, 18), Vector3(52, 0, 14)],
	]
	for r in runs:
		var a: Vector3 = r[0]
		var b: Vector3 = r[1]
		var on_platform := absf(a.x) <= 16.0 and absf(b.x) <= 16.0 and absf(a.z) <= 10.0 and absf(b.z) <= 10.0
		var n := maxi(1, int(a.distance_to(b) / 2.0))
		for k in n:
			var p := a.lerp(b, (k + 0.5) / n)
			var along := (b - a).normalized()
			var yaw_w := atan2(along.x, along.z) + yaw
			var w := _at(p) if on_platform else _world(p)
			var h := 0.9 if on_platform else 1.0 + 0.3 * sin(k * 1.7)
			var xform := Transform3D(Basis(Vector3.UP, yaw_w), w + Vector3(0, h * 0.5 - (0.0 if on_platform else 0.3), 0))
			props._box(Vector3(0.7, h + (0.0 if on_platform else 0.3), a.distance_to(b) / n + 0.05), props.stone_wall, xform, parent)
			props._solid(Vector3(0.7, h, a.distance_to(b) / n), xform, parent)
