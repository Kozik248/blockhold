extends SceneTree
const G = preload("res://scripts/world/segment_geometry.gd")
const Vision = preload("res://scripts/combat/unit_line_of_sight.gd")
class GeometryWorld extends Node3D:
	var boxes: Dictionary = {}
	func get_voxel_material(cell: Vector3i) -> int: return 2 if boxes.has(cell) else 0
	func get_block_state(cell: Vector3i) -> Dictionary: return {"anchor":cell}
	func get_cell_collision_boxes(cell: Vector3i) -> Array[AABB]:
		var result: Array[AABB] = []
		if boxes.has(cell): result.append(boxes[cell])
		return result
var checks := 0
var failures := 0
func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: "+message)
func _distance_squared(point: Vector3, half_segment: float) -> float:
	var y := float(point.y)-clampf(point.y,-half_segment,half_segment)
	return float(point.x)*point.x+y*y+float(point.z)*point.z
func _capsule_oracle(start: Vector3, finish: Vector3, radius: float, height: float) -> float:
	# Independent convex-distance minimization, then bisection of first crossing.
	var half_segment := height*0.5-radius
	if _distance_squared(start,half_segment) <= radius*radius: return 0.0
	var low := 0.0
	var high := 1.0
	for iteration in range(64):
		var a := (2.0*low+high)/3.0
		var b := (low+2.0*high)/3.0
		if _distance_squared(start.lerp(finish,a),half_segment) < _distance_squared(start.lerp(finish,b),half_segment): high = b
		else: low = a
	var closest := (low+high)*0.5
	if _distance_squared(start.lerp(finish,closest),half_segment) > radius*radius: return -1.0
	low = 0.0
	high = closest
	for iteration in range(50):
		var middle := (low+high)*0.5
		if _distance_squared(start.lerp(finish,middle),half_segment) <= radius*radius: high = middle
		else: low = middle
	return high
func _box_oracle(start: Vector3, finish: Vector3, box: AABB) -> float:
	if box.has_point(start): return 0.0
	var point: Variant = box.intersects_segment(start,finish)
	if point == null: return -1.0
	var delta := finish-start
	var axis := delta.abs().max_axis_index()
	if delta[axis] == 0.0: return 0.0
	return (point[axis]-start[axis])/delta[axis]
func _initialize() -> void:
	var box := AABB(Vector3.ONE,Vector3.ONE)
	_check(G.box_entry(Vector3(0,1.5,1.5),Vector3(4,1.5,1.5),box) == 0.25,"box first entry retains normalized finite parameter")
	_check(G.box_entry(Vector3(0,1.5,1.5),Vector3(0.9,1.5,1.5),box) < 0.0,"ray intersection beyond segment is excluded")
	_check(G.box_entry(Vector3(1.5,1.5,1.5),Vector3(1.5,1.5,1.5),box) == 0.0,"stationary point inside box contacts immediately")
	_check(G.box_entry(Vector3.ZERO,Vector3.ZERO,box) < 0.0,"stationary outside point is a miss")
	_check(G.box_entry(Vector3.ZERO,Vector3.ONE,box) == 1.0,"closed endpoint contact included")
	_check(G.box_entry(Vector3.ZERO,Vector3.ONE,AABB(Vector3.ONE,-Vector3.ONE)) < 0.0,"negative box extents rejected")
	_check(G.box_entry(Vector3(NAN,0,0),Vector3.ONE,box) < 0.0,"nonfinite segment rejected")
	_check(G.capsule_entry(Vector3(-2,0,0),Vector3(2,0,0),0.5,2.0) == 0.375,"capsule side first entry")
	_check(G.capsule_entry(Vector3(0,2,0),Vector3(0,-2,0),0.5,2.0) == 0.25,"capsule upper hemisphere first entry")
	_check(G.capsule_entry(Vector3(0,-2,0),Vector3(0,2,0),0.5,2.0) == 0.25,"capsule lower hemisphere first entry")
	_check(G.capsule_entry(Vector3.ZERO,Vector3.ZERO,0.5,2.0) == 0.0,"zero segment inside capsule")
	_check(G.capsule_entry(Vector3(1,0,0),Vector3(1,0,0),0.5,2.0) < 0.0,"zero segment outside capsule")
	_check(G.capsule_entry(Vector3(-2,0.5,0.5),Vector3(2,0.5,0.5),0.5,2.0) == 0.5,"closed capsule tangent")
	_check(G.capsule_entry(Vector3(2,0,0),Vector3(0.5,0,0),0.5,2.0) == 1.0,"endpoint touches capsule exactly")
	_check(G.capsule_entry(Vector3(2,0,0),Vector3(0.6,0,0),0.5,2.0) < 0.0,"capsule contact beyond endpoint excluded")
	_check(G.capsule_entry(Vector3(0,0,2),Vector3(0,0,-2),0.5,1.0) == 0.375,"height twice radius degenerates to sphere")
	for bad: float in [NAN,INF,-1.0,0.0]: _check(G.capsule_entry(Vector3.ZERO,Vector3.ONE,bad,2.0) < 0.0,"invalid radius rejected")
	_check(G.capsule_entry(Vector3.ZERO,Vector3.ONE,0.5,0.5) < 0.0,"invalid capsule height rejected")
	var shape := CapsuleShape3D.new()
	shape.radius = 0.5
	shape.height = 2.0
	var pose := Transform3D(Basis.from_euler(Vector3(0.4,0.7,-0.2)).scaled(Vector3(2.0,0.5,1.5)),Vector3(13,4,-7))
	_check(is_equal_approx(G.transformed_capsule_entry(pose*Vector3(-2,0,0),pose*Vector3(2,0,0),shape,pose),0.375),"fraction invariant under translated rotated nonuniform scale")
	pose.basis.x = Vector3.ZERO
	_check(G.transformed_capsule_entry(Vector3.ZERO,Vector3.ONE,shape,pose) < 0.0,"singular transform rejected before inverse")
	_check(G.transformed_capsule_entry(Vector3.ZERO,Vector3.ONE,null,Transform3D.IDENTITY) < 0.0,"null capsule rejected")
	var rng := RandomNumberGenerator.new()
	rng.seed = 194277
	for index in range(1200):
		var start := Vector3(rng.randf_range(-3,3),rng.randf_range(-3,3),rng.randf_range(-3,3))
		var finish := Vector3(rng.randf_range(-3,3),rng.randf_range(-3,3),rng.randf_range(-3,3))
		var actual := G.capsule_entry(start,finish,0.5,2.0)
		var expected := _capsule_oracle(start,finish,0.5,2.0)
		_check((actual < 0.0 and expected < 0.0) or (actual >= 0.0 and expected >= 0.0 and absf(actual-expected) < 0.00002),"capsule agrees with independent convex-distance oracle %d"%index)
	var world := GeometryWorld.new()
	root.add_child(world)
	for index in range(80):
		var cell := Vector3i(rng.randi_range(1,10),rng.randi_range(1,10),rng.randi_range(1,10))
		world.boxes[cell] = AABB(Vector3(cell)+Vector3.ONE*0.1,Vector3.ONE*0.8)
	for index in range(1600):
		var start := Vector3(rng.randf_range(0.1,11.9),rng.randf_range(0.1,11.9),rng.randf_range(0.1,11.9))
		var finish := Vector3(rng.randf_range(0.1,11.9),rng.randf_range(0.1,11.9),rng.randf_range(0.1,11.9))
		if index%3 == 0: start = start.floor()
		if index%5 == 0: finish = finish.floor()
		if index%7 == 0: finish.y = start.y
		if index%11 == 0: finish = start
		var expected := INF
		for sample: AABB in world.boxes.values():
			var t := _box_oracle(start,finish,sample)
			if t >= 0.0:
				expected = minf(expected,t)
		var result := Vision.first_contact(world,start,finish)
		_check(result.valid and result.hit == is_finite(expected) and (not result.hit or absf(result.t-expected) < 0.00001),"nearest contact equals exhaustive Godot-box oracle %d"%index)
		_check(Vision.clear_segment(world,start,finish) == (not result.hit),"boolean visibility agrees with nearest contact %d"%index)
	world.boxes.clear()
	world.boxes[Vector3i(3,2,2)] = AABB(Vector3(3,2,2),Vector3.ONE)
	world.boxes[Vector3i(8,2,2)] = AABB(Vector3(8,2,2),Vector3.ONE)
	var first := Vision.first_contact(world,Vector3(1.5,2.5,2.5),Vector3(8.5,2.5,2.5))
	_check(first.anchor == Vector3i(3,2,2) and is_equal_approx(first.t,1.5/7.0),"goal-cell obstacle cannot eclipse nearer interior obstacle")
	var reverse := Vision.first_contact(world,Vector3(10.5,2.5,2.5),Vector3(1.5,2.5,2.5))
	_check(reverse.anchor == Vector3i(8,2,2) and is_equal_approx(reverse.t,1.5/9.0),"reverse traversal chooses entry from opposite face")
	var invalid := Vision.first_contact(world,Vector3(-1,1,1),Vector3.ONE)
	_check(not invalid.valid and not invalid.hit and invalid.t == -1.0,"invalid query distinguishable from clear geometry")
	var metrics := {"cells":0,"anchors":0}
	Vision.first_contact(world,Vector3(0.5,0.5,0.5),Vector3(127.5,63.5,127.5),metrics)
	_check(metrics.cells < 2000,"nearest query remains bounded by crossed cells, not volume")
	world.free()
	print("%s: segment geometry (%d checks, %d failures)."%["PASS" if failures == 0 else "FAIL",checks,failures])
	quit(0 if failures == 0 else 1)
