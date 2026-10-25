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
	var scene := Fixture.create(self)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	for x in range(8, 10): Fixture.set_cell(world, Vector3i(x, 1, 8), C.BlockType.STONE)
	Fixture.set_cell(world, Vector3i(12, 1, 8), C.BlockType.STONE)
	Fixture.sync(world)
	var marker := Fixture.marker(world, Vector3i(8, 1, 8), Vector3i(2, 1, 1))
	var automatic := Fixture.marker(world, Vector3i(12, 1, 8), Vector3i.ONE)
	for flag: TaskMarker3D in [marker, automatic]: flag.set_process(false)
	var first := world.get_workers()[0] as WorkerAI
	var second := Fixture.extra_worker(world, Vector3i(4, 0, 3))
	var third := Fixture.extra_worker(world, Vector3i(5, 0, 3))
	first.command_assign_marker(marker)
	second.command_assign_marker(marker)
	marker.set_worker_limit(1)
	marker.set_work_enabled(false)
	automatic.set_staffing(2, 2)
	world.get_task_manager().claim_auto_marker(third)
	var marker_id: int = world.get_entity_id(marker)
	var automatic_id: int = world.get_entity_id(automatic)
	var first_id: int = world.get_entity_id(first)
	var second_id: int = world.get_entity_id(second)
	var snapshot := world.serialize()
	_check(snapshot.task_markers[0].get("manual_workers", []) == [first_id, second_id], "checkpoint stores manual crew as stable value-only actor IDs")
	for value: Variant in [true, "crew", [true], [first_id, first_id], [marker_id], [999999999]]:
		var invalid := snapshot.duplicate(true)
		invalid.task_markers[0].manual_workers = value
		_check(world.deserialize(invalid) != OK and world.resolve_entity(marker_id) == marker and first.assigned_marker() == marker,
			"invalid crew rejects before teardown: %s" % str(value))
	var duplicate := snapshot.duplicate(true)
	duplicate.task_markers[1].manual_workers = [first_id]
	_check(world.deserialize(duplicate) != OK and first.assigned_marker() == marker, "one actor cannot belong to two restored crews")
	var foreign := snapshot.duplicate(true)
	foreign.task_markers[0].faction_id = Faction.Id.HOSTILE
	_check(world.deserialize(foreign) != OK and first.assigned_marker() == marker, "foreign crew reference rejects before teardown")
	var stopped := snapshot.duplicate(true)
	for record: Dictionary in stopped.workers:
		if record.entity_id == first_id: record.unit_order = preload("res://scripts/combat/unit_order.gd").create(2)
	_check(world.deserialize(stopped) != OK, "saved Stop cannot also imply a mining assignment")
	_check(world.deserialize(snapshot) == OK, "manual crew checkpoint accepted")
	marker = world.resolve_entity(marker_id) as TaskMarker3D
	automatic = world.resolve_entity(automatic_id) as TaskMarker3D
	first = world.resolve_entity(first_id) as WorkerAI
	second = world.resolve_entity(second_id) as WorkerAI
	_check(marker.get_assigned_worker_count() == 2 and marker.worker_limit == 1 and not marker.work_enabled
		and first.assigned_marker() == marker and second.assigned_marker() == marker,
		"Load restores exact paused manual crew even above a lowered recruitment limit")
	_check(automatic.get_assigned_worker_count() == 0 and automatic.auto_workers == 2, "automatic staffing is recomputed rather than serialized as manual crew")
	_check(not first._auto_marker_assignment and not second._auto_marker_assignment, "restored explicit crew cannot be released by an Auto target change")
	var legacy := world.serialize()
	for record: Dictionary in legacy.task_markers: record.erase("manual_workers")
	_check(world.deserialize(legacy) == OK and world.resolve_entity(marker_id).get_assigned_worker_count() == 0,
		"older checkpoints without crew intent retain legacy unassigned behavior")
	scene.free()
	print("%s: marker crew checkpoint (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
