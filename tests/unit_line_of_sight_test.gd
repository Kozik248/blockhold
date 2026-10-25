extends SceneTree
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
func _oracle(world: GeometryWorld, start: Vector3, finish: Vector3) -> bool:
	for box: AABB in world.boxes.values():
		if box.has_point(start) or box.has_point(finish) or box.intersects_segment(start,finish) != null: return false
	return true
func _initialize() -> void:
	var world := GeometryWorld.new()
	root.add_child(world)
	var metrics := {"cells":0,"anchors":0}
	_check(Vision.clear_segment(world,Vector3(1.5,1.5,1.5),Vector3(101.5,51.5,101.5),metrics) and metrics.cells < 1000,"long diagonal traversal scales with crossed cells rather than bounding volume")
	var rng := RandomNumberGenerator.new()
	rng.seed = 771930
	for index in range(35):
		var cell := Vector3i(rng.randi_range(1,7),rng.randi_range(1,7),rng.randi_range(1,7))
		world.boxes[cell] = AABB(Vector3(cell)+Vector3.ONE*0.15,Vector3.ONE*0.7)
	for index in range(1500):
		var start := Vector3(rng.randf_range(0.1,8.9),rng.randf_range(0.1,8.9),rng.randf_range(0.1,8.9))
		var finish := Vector3(rng.randf_range(0.1,8.9),rng.randf_range(0.1,8.9),rng.randf_range(0.1,8.9))
		if index%3 == 0: start = start.floor()
		if index%5 == 0: finish = finish.floor()
		if index%7 == 0: finish.y = start.y
		if index%11 == 0: finish = start
		if index < 25 and Vision.clear_segment(world,start,finish) != _oracle(world,start,finish): print("TRACE mismatch index=",index," start=",start," finish=",finish," actual=",Vision.clear_segment(world,start,finish)," expected=",_oracle(world,start,finish))
		_check(Vision.clear_segment(world,start,finish) == _oracle(world,start,finish),"supercover equals exhaustive actual-box oracle %d"%index)
		_check(Vision.clear_segment(world,finish,start) == _oracle(world,finish,start),"reverse segment equals exhaustive oracle %d"%index)
	world.boxes.clear()
	world.boxes[Vector3i(2,2,2)] = AABB(Vector3(2,2,2),Vector3.ONE)
	for pair: Array in [[Vector3(1,2,2),Vector3(4,2,2)],[Vector3(1,1,2),Vector3(4,4,2)],[Vector3(3,2.5,1),Vector3(3,2.5,4)],[Vector3(2,2,2),Vector3(2,2,2)],[Vector3(3,3,3),Vector3(3,3,3)]]:
		_check(Vision.clear_segment(world,pair[0],pair[1]) == _oracle(world,pair[0],pair[1]),"grid corner/plane/zero segment matches exact collision")
	_check(not Vision.clear_segment(world,Vector3(NAN,0,0),Vector3.ONE) and not Vision.clear_segment(world,Vector3(-1,1,1),Vector3.ONE) and not Vision.clear_segment(world,Vector3.ONE,Vector3(128,1,1)),"nonfinite and out-of-world endpoints reject without scanning")
	for coordinate: float in [4294967296.0,1e30,-1e30]:
		_check(not Vision.clear_segment(world,Vector3(coordinate,1,1),Vector3.ONE),"large finite coordinate rejects before integer conversion")
	world.free()
	print("%s: unit line of sight (%d checks, %d failures)."%["PASS" if failures == 0 else "FAIL",checks,failures])
	quit(0 if failures == 0 else 1)
