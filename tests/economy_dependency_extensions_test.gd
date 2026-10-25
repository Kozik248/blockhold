extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const Data = preload("res://tests/economy_extensions_test.gd")
const E = preload("res://scripts/economy/economy_catalog.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const Diagnostics = preload("res://scripts/ui/work_diagnostics.gd")
var checks := 0
var failures := 0
func _check(condition: bool, text: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: " + text)
func _initialize() -> void: call_deferred("_run")
func _run() -> void:
	var scene := Fixture.create(self)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	if not E.load_data(Data.extended()) or not C.register_scene(load("res://scenes/fixtures/test_loom.tscn")) or not C.register_scene(load("res://scenes/fixtures/test_rope_block.tscn")):
		printerr("FAIL: extension fixture setup")
		scene.free()
		quit(1)
		return
	for cell: Vector3i in [Vector3i(4,1,5),Vector3i(6,1,5),Vector3i(8,1,5),Vector3i(12,1,5)]:
		world._register_block(cell,C.BlockType.STOCKPILE,0,C.BlockType.WOOD_PLANK)
	var station := Vector3i(10,1,5)
	world._register_block(station,46 as C.BlockType,0,C.BlockType.WOOD_PLANK)
	Fixture.sync(world)
	var original_ids: Array[int] = []
	for material: int in [32,32,32,6,33,2]:
		var body := world.deposit_resource(material as C.BlockType)
		_check(body != null,"fixture deposits real frozen stock")
		if body != null: original_ids.append(world.get_resource_id(body))
	var manager := world.get_node("TaskManager") as TaskManager
	var supply := manager._dependency_supply()
	var planned: Array[Dictionary] = []
	var possible := manager._plan_material(33 as C.BlockType,1,supply.duplicate(),planned,station,[])
	var warehouse := world.get_warehouse()
	print("PROBE stored_fiber=%d stored_rope=%d supply_fiber=%d supply_rope=%d plan=%s batches=%d" % [
		warehouse.material_count(32 as C.BlockType),warehouse.material_count(33 as C.BlockType),
		int(supply.get(32,0)),int(supply.get(33,0)),possible,planned.size()])
	_check(supply.get(32,0) == 3 and supply.get(33,0) == 1,"stored extensions have their exact dependency credit")
	_check(supply.get(1,0) == 0 and supply.get(2,0) == 1,"legacy aliases count distinct physical IDs without double credit")
	_check(possible and planned.is_empty(),"existing extended output satisfies demand without duplicate production")
	var snapshot := Diagnostics.capture(manager)
	_check(snapshot.capacity.get(32,false) and snapshot.capacity.get(33,false),"diagnostics recognize compatible capacity for all registered materials")
	_check(warehouse.reserve(9001,Vector3i(-1,-1,-1),33 as C.BlockType),"another task can reserve the existing rope")
	supply = manager._dependency_supply()
	planned.clear()
	_check(supply.get(33,0) == 0 and manager._plan_material(33 as C.BlockType,1,supply.duplicate(),planned,station,[]) and planned.size() == 1,
		"reserved output has no free credit, but stored extended ingredients plan one installed recipe")
	var target := Vector3i(12,1,9)
	_check(world.place_blueprint(target,47 as C.BlockType,0),"normal build demand binds extended input")
	var task := manager.tasks.filter(func(value: Dictionary): return value.type == TaskManager.TaskType.BUILD and value.target_cell == target)[0] as Dictionary
	_check(manager._resolve_crafting_dependencies(),"normal dependency resolver appends automatic extended production")
	var batches := manager.tasks.filter(func(value: Dictionary): return manager._is_crafting(value) and value.station_id == 46)
	_check(batches.size() == 1 and int(batches[0].dependency_of) == int(task.id),"one automatic batch belongs to the original build demand")
	manager._resolve_crafting_dependencies()
	_check(manager.tasks.filter(func(value: Dictionary): return manager._is_crafting(value) and value.station_id == 46).size() == 1,
		"existing promise prevents duplicate automatic batches on repeated polling")
	_check(warehouse.reserve(9002,Vector3i(-1,-1,-1),32 as C.BlockType),"another task reserves one extended ingredient")
	supply = manager._dependency_supply()
	var before := supply.duplicate()
	planned.clear()
	_check(not manager._plan_material(33 as C.BlockType,4,supply,planned,station,[]) and planned.is_empty() and supply == before,
		"insufficient free extended ingredients reject planning atomically")
	warehouse.release(9002)
	world.block_states.erase(station)
	world._block_owners.erase(station)
	Fixture.set_cell(world,station,C.BlockType.AIR)
	manager.unregister_workstation(station)
	var reason := Diagnostics.task_reason(manager,task,Diagnostics.capture(manager))
	_check(reason.code == "NO_PRODUCER" and reason.text.contains(C.display_name(46 as C.BlockType)),"missing extended producer is named from the installed catalogue")
	_check(original_ids.all(func(id: int): return world.resolve_resource(id) != null) and warehouse.total_count() == 6,
		"read-only planning and diagnostics do not consume or clone any original stock")
	warehouse.release(9001)
	print("%s: stored extended dependency supply (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL",checks,failures])
	scene.free()
	quit(0 if failures == 0 else 1)
