extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const Validator = preload("res://scripts/system/save_state_validator.gd")
var checks := 0
var failures := 0
var publication_errors := 0
func _initialize() -> void: call_deferred("_run")
func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + text)
func _until(condition: Callable, seconds: float = 55.0) -> bool:
	for index in range(ceili(seconds * 60.0)):
		if condition.call(): return true
		await physics_frame
	return bool(condition.call())
func _run() -> void:
	var scene := Fixture.create(self, true)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var worker := world.get_workers()[0] as WorkerAI
	var rack := world.get_weapon_rack()
	var plate := Vector3i(5, 0, 3)
	world._register_block(plate, C.BlockType.STOCKPILE, 0, C.BlockType.WOOD_PLANK)
	Fixture.sync(world)
	var sword := world.deposit_resource(C.BlockType.SWORD, plate)
	var item_id: int = sword.resource_id
	rack.cell = Vector3i(7, 0, 3)
	rack.set_active(true)
	worker.autonomy_enabled = true
	rack.equipment_changed.connect(func():
		if Validator.validate(world.serialize()) != OK: publication_errors += 1)
	_check(await _until(func(): return rack.charges == 1), "native hauler supplies original stored sword")
	_check(rack.equipment_resource_id == item_id and worker.carried_resource_id == 0
		and world.resolve_resource(item_id) == null, "delivery transfers the original identity exclusively into rack")
	var checkpoint := world.serialize()
	_check(world.deserialize(checkpoint) == OK, "supplied rack checkpoint restores through real world")
	rack = world.get_weapon_rack()
	worker = world.get_workers()[0]
	worker.autonomy_enabled = true
	_check(rack.equipment_resource_id == item_id and rack.charges == 1, "restored rack owns that same physical item")
	rack.equipment_changed.connect(func():
		if Validator.validate(world.serialize()) != OK: publication_errors += 1)
	_check(world.execute_game_command(world.make_rearm_command(worker, rack)).accepted == 1, "paid rearm command begins")
	_check(await _until(func(): return worker.role == WorkerAI.Role.KNIGHT), "native arrival equips one knight")
	_check(worker.equipment_resource_id == item_id and rack.equipment_resource_id == 0 and rack.charges == 0,
		"equipment transfer retains original identity with exactly one owner")
	_check(publication_errors == 0, "synchronous equipment-change observers always see a valid single-owner snapshot")
	checkpoint = world.serialize()
	_check(world.deserialize(checkpoint) == OK and world.get_workers()[0].equipment_resource_id == item_id,
		"worn item survives real checkpoint")
	worker = world.get_workers()[0]
	rack = world.get_weapon_rack()
	_check(worker.command_return_work() and worker.equipment_resource_id == 0, "return clears worn identity before publishing drop")
	_check(await _until(func(): return rack.charges == 1), "native return haul resupplies the sword")
	_check(rack.equipment_resource_id == item_id, "second rack delivery still owns the first original sword")
	_check(world.execute_game_command(world.make_rearm_command(worker, rack)).accepted == 1
		and await _until(func(): return worker.role == WorkerAI.Role.KNIGHT), "same reusable equipment promotes after second actual arrival")
	_check(worker.equipment_resource_id == item_id, "second promotion never allocates another sword ID")
	world.get_debris_pool().activations_per_frame = 0
	worker.take_damage(10000)
	_check(worker.state == WorkerAI.State.DEAD and worker.equipment_resource_id == 0, "death clears equipped ownership")
	checkpoint = world.serialize()
	var drops: Array = checkpoint.debris.filter(func(item: Dictionary): return item.resource_id == item_id)
	_check(drops.size() == 1 and drops[0].material_id == C.BlockType.SWORD, "death queues the same sword exactly once under exhausted pool budget")
	worker.take_damage(10000)
	_check(world.serialize().debris.filter(func(item: Dictionary): return item.resource_id == item_id).size() == 1,
		"repeated damage on dead worker cannot duplicate equipment drop")
	_check(checkpoint.workers.is_empty() and world.deserialize(checkpoint) == OK
		and world.get_workers().is_empty() and world.get_node("WorkerAI").equipment_resource_id == 0,
		"dead worker and deferred equipment drop restore without phantom worn sword")
	world.get_debris_pool().activations_per_frame = 8
	_check(await _until(func(): return world.resolve_resource(item_id) != null, 5.0), "restored queued drop activates with original identity")
	scene.free()
	print("%s: equipment identity physics (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)
