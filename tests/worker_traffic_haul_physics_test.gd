extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("_run")
func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + text)
func _run() -> void:
	var scene := Fixture.create(self, true)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var worker := world.get_workers()[0] as WorkerAI
	var stopped := Fixture.extra_worker(world, Vector3i(9, 0, 3), true)
	var plate := Vector3i(10, 0, 3)
	world._register_block(plate, C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
	Fixture.sync(world)
	stopped.command_stop()
	worker.autonomy_enabled = true
	worker.move_speed = 2.5
	var ore := world.spawn_debris(C.BlockType.ORE, world.to_global(Vector3(6.5, 1.3, 3.5)))
	var id: int = ore.resource_id
	var nearest := INF
	var delivered := false
	for frame in range(60 * 45):
		nearest = minf(nearest, worker.global_position.distance_to(stopped.global_position))
		var body := world.resolve_resource(id)
		if is_instance_valid(body) and body.stored:
			delivered = true
			break
		await physics_frame
	_check(delivered, "autonomous native hauler finds another palette access around stationary Stop")
	_check(nearest >= 0.55, "haul route and traffic detours never enter stopped peer capsule")
	_check(stopped.current_cell == Vector3i(9, 0, 3) and stopped.unit_order.kind == stopped.Orders.Kind.STOP,
		"logistics never overrides explicit user Stop")
	var snapshot := world.serialize()
	var originals: Array = snapshot.debris.filter(func(item: Dictionary): return item.resource_id == id)
	_check(originals.size() == 1 and originals[0].material_id == C.BlockType.ORE and originals[0].stored,
		"native alternate access preserves one original ore identity and quantity")
	_check(world.deserialize(snapshot) == OK and world.resolve_resource(id).stored,
		"traffic-aware delivery checkpoint restores exact stored item")
	scene.free()
	print("%s: worker traffic haul physics (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
