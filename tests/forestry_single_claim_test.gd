extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const Cmd = preload("res://scripts/system/game_command.gd")
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("run")
func check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr("FAIL: " + message)
func scenario(harvesting: bool) -> void:
	var scene := Fixture.create(self)
	current_scene = scene
	var world: VoxelWorldManager = scene.get_node("VoxelWorldManager")
	world._register_block(Vector3i(2,0,2),C.BlockType.STOCKPILE,0,C.BlockType.WOOD_PLANK)
	var tree: TreeEntity
	if harvesting: tree = world.spawn_tree(Vector3i(7,0,7))
	Fixture.sync(world)
	var result: Dictionary = world.execute_game_command(world.make_world_command(Cmd.Kind.FORESTRY_AREA,Vector3i(6,0,6),{"end":Vector3i(10,0,10)}))
	check(result.get("accepted",0) == 1,"ordinary command creates persistent forestry zone")
	var marker := world.resolve_entity(result.get("entity_id",0)) as TaskMarker3D
	var worker: WorkerAI = world.get_workers()[0]
	worker.command_assign_marker(marker)
	check(worker.current_task.get("type",-1) == TaskManager.TaskType.CHOP_TREE if harvesting else worker.current_task.is_empty(),"fixture owns exactly the expected initial harvest claim")
	var original_task_id: int = worker.current_task.get("id",0)
	var body := world.spawn_debris(208 as C.BlockType,world.to_global(Vector3(8.5,1.4,8.5)))
	body.freeze = true
	body.sleeping = true
	check(body.is_available() and body in marker.zone_resources(),"loose fiber is genuinely available inside the zone")
	var manager := world.get_task_manager()
	var requested: Dictionary = manager.get_marker_task(worker)
	if harvesting:
		check(requested.is_empty(),"repeat adapter request cannot assign haul while harvest is reserved")
		check(not manager.has_marker_resources(worker),"repeat request does not reserve loose fiber behind active harvest")
		check(worker.current_task.get("id",0) == original_task_id and manager.get_tree_target(worker.current_task) == tree and manager.owns_task(original_task_id,worker.get_instance_id()),"rejected repeat leaves original tree and owner intact")
	else:
		check(requested.get("type",-1) == TaskManager.TaskType.HAUL and manager.get_resource(requested) == body,"idle forestry crew still recovers the exact available fiber")
		check(manager.has_marker_resources(worker) and manager._marker_drops[worker.get_instance_id()].size() == 1,"one recovered resource has one durable runtime receipt")
		var count_before: int = manager.tasks.size()
		check(manager.get_marker_task(worker).is_empty() and manager.tasks.size() == count_before and manager._marker_drops[worker.get_instance_id()].size() == 1,"repeated idle adapter call cannot duplicate recovered receipt or task")
	scene.free()
func run() -> void:
	scenario(true)
	scenario(false)
	print("%s: forestry single claim (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL",checks,failures])
	quit(0 if failures == 0 else 1)
