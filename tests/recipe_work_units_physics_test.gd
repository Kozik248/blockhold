extends "res://tests/station_recipe_physics_test.gd"
var contact_errors := 0
var contact_count := 0
func _observe_contact(worker: WorkerAI) -> void:
	if not worker._feedback._external_work or absf(worker._feedback._lean-deg_to_rad(worker.work_tilt_degrees)) > 0.01: contact_errors += 1
	contact_count += 1
func _run() -> void:
	var data := Recipes.data()
	var chosen: Dictionary = data.recipes.back()
	chosen.version = 2
	chosen.erase("work_seconds")
	chosen.work_units = 10
	var scene := Fixture.create(self,true)
	current_scene = scene
	world = scene.get_node("VoxelWorldManager")
	_check(E.load_data(data) and C.register_scene(load("res://scenes/fixtures/test_loom.tscn")), "unit-count recipe registers")
	var station := Vector3i(8,1,8)
	world._register_block(station,46 as C.BlockType,0,C.BlockType.WOOD_PLANK)
	var plates: Array[Vector3i] = [Vector3i(2,0,3),Vector3i(5,0,3),Vector3i(8,0,3),Vector3i(11,0,3),Vector3i(2,0,5),Vector3i(5,0,5)]
	for cell: Vector3i in plates: world._register_block(cell,C.BlockType.STOCKPILE,0,C.BlockType.WOOD_PLANK)
	Fixture.sync(world)
	var original_ids: Array[int] = []
	for index in range(10):
		var body := world.deposit_resource(32 as C.BlockType,plates[index/4])
		if body != null: original_ids.append(body.resource_id)
	_check(original_ids.size() == 10, "ten distinct physical ingredients exist")
	var worker := world.get_workers()[0] as WorkerAI
	worker.autonomy_enabled = true
	worker.move_speed = 8.0
	worker.work_cycle_seconds = 2.0
	worker._feedback.work_stroke.connect(func(): _observe_contact(worker))
	var result := world.execute_game_command(world.make_world_command(Cmd.Kind.CRAFT,station,{"batches":1,"recipe_key":"test.fabric"}))
	_check(result.accepted == 1, "ordinary command accepts unit recipe")
	var intent_id: int = world.serialize().task_intents[0].id
	var manager := world.get_task_manager()
	_check(await _until(func(): return worker.state == WorkerAI.State.WORKING and worker._craft_work_units >= 2), "native hauler delivers every ingredient and completes tool contacts")
	worker.set_physics_process(false)
	var earned := worker._craft_work_units
	_check(earned >= 2 and earned < 10 and contact_count == earned and contact_errors == 0, "only actual simulation-owned contacts earn work at the posed tool peak")
	_check(world.serialize().debris.all(func(item: Dictionary): return item.material_id != 34), "partial work produces no early fabric")
	if DisplayServer.get_name() != "headless":
		scene.get_node("MainHUD").hide()
		scene.get_node("HUD").hide()
		scene.get_node("CameraBase").set_view(world.to_global(Vector3(8,1,8)),20.0,-35.0,10.0,true)
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png("res://output/recipe-work-contact.png") == OK, "GPU captures actual simulation-driven work pose at partial production")
	var phase := worker._craft_cycle_phase
	worker.set_physics_process(true)
	paused = true
	for frame in range(5): await process_frame
	_check(worker._craft_work_units == earned and worker._craft_cycle_phase == phase, "pause freezes authoritative work clock and progress")
	paused = false
	worker.set_physics_process(false)
	_check(manager.edit_intent(intent_id,false) and manager.find_intent(intent_id).work_units == earned, "manual pause interrupts actor while retaining completed units")
	_check(not worker._feedback._working, "interruption stops the independently driven tool pose")
	var live := world.serialize()
	_check(live.task_intents[0].version == 3 and live.task_intents[0].work_units == earned and live.task_intents[0].work_seconds == 0.0, "snapshot contains completed work units without invented seconds")
	var id := world.get_entity_id(worker)
	_check(world.deserialize(live) == OK, "paused partial unit work restores")
	worker = world.resolve_entity(id) as WorkerAI
	_check(worker.work_cycle_seconds == 2.0, "local authored simulation pacing survives save/load")
	worker.move_speed = 8.0
	worker._feedback.work_stroke.connect(func(): _observe_contact(worker))
	_check(manager.edit_intent(intent_id,true), "normal intent resume is accepted")
	_check(await _until(func(): return worker.state == WorkerAI.State.WORKING), "restored native worker reacquires refunded ingredients")
	_check(worker._craft_work_units == earned and worker._craft_cycle_phase >= 0.0 and worker._craft_cycle_phase < 0.5, "only completed units survive; interrupted partial cycle restarts")
	var finished := await _until(func(): return world.get_warehouse().material_count(34 as C.BlockType) == 1)
	_check(finished and contact_count == 10 and contact_errors == 0, "exactly ten observed contacts across interruption produce and store one fabric")
	var final := world.serialize()
	_check(final.debris.filter(func(item: Dictionary): return item.material_id == 34).size() == 1 and final.debris.all(func(item: Dictionary): return item.resource_id not in original_ids), "original ingredient IDs are consumed exactly once")
	_check(world.deserialize(final) == OK and world.get_warehouse().material_count(34 as C.BlockType) == 1, "completed unit production restores without another product")
	scene.free()
	E.load_data(JSON.parse_string(FileAccess.get_file_as_string(E.SOURCE)))
	C.reload_defaults()
	paused = false
	print("%s: recipe work units physics (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL",checks,failures])
	quit(0 if failures == 0 else 1)
