extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const Data = preload("res://tests/halberdier_fixture.gd")
const Equipment = preload("res://scripts/economy/equipment_catalog.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const Cmd = preload("res://scripts/system/game_command.gd")
const Validator = preload("res://scripts/system/save_state_validator.gd")
const Orders = preload("res://scripts/combat/unit_order.gd")
var checks := 0
var failures := 0
var publication_errors := 0
func _initialize() -> void: call_deferred("run")
func check(ok: bool,message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: "+message)
func until(condition: Callable,seconds: float = 65.0) -> bool:
	for frame in range(ceili(seconds*60.0)):
		if condition.call(): return true
		await physics_frame
	return bool(condition.call())
func run() -> void:
	var scene := Fixture.create(self,true)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	check(Data.install(),"install test-only polearm kit; no default class products changed")
	var rack := world.get_weapon_rack()
	rack.cell = Vector3i(7,0,3)
	rack.set_active(true)
	check(world.execute_game_command(world.make_game_command(Cmd.Kind.SET_RACK_LOADOUT,[],Vector3i.ZERO,world.get_entity_id(rack),0,{"key":Data.KEY})).accepted == 1,"ordinary command selects optional melee kit")
	for index in range(2): world._register_block(Vector3i(3+index*3,0,6),C.BlockType.STOCKPILE,0,C.BlockType.WOOD_PLANK)
	Fixture.sync(world)
	var ids: Array[int] = []
	for index in range(2):
		var body := world.deposit_resource((34 if index == 0 else 33) as C.BlockType,Vector3i(3+index*3,0,6))
		check(body != null,"stored physical kit resource %d"%index)
		if body != null: ids.append(body.resource_id)
	var worker := world.get_workers()[0] as WorkerAI
	var id := world.get_entity_id(worker)
	worker.move_speed = 4.0
	worker.autonomy_enabled = true
	worker.take_damage(4.75)
	rack.equipment_changed.connect(func():
		if Validator.validate(world.serialize()) != OK: publication_errors += 1)
	check(await until(func(): return rack._loadout_items.size() == 1),"first real delivery alone cannot equip")
	check(not rack.has_equipment() and not worker.request_rearm(rack),"incomplete kit grants no role or HP")
	check(await until(func(): return rack.has_equipment()),"native logistics deliver both original items")
	check(world.execute_game_command(world.make_rearm_command(worker,rack)).accepted == 1,"rearm remains a normal command")
	check(await until(func(): return worker.role == WorkerAI.Role.HALBERDIER),"arrival preserves catalog role instead of forcing knight")
	check(worker.get_equipment_loadout().items.map(func(row: Dictionary): return row.resource_id) == ids,"all original IDs now belong to the paid soldier")
	worker.abort_task("Sprawdzenie przerwania po rzeczywistym przezbrojeniu.")
	check(worker.state == WorkerAI.State.GUARDING and worker.role == WorkerAI.Role.HALBERDIER,"interrupt returns paid extended military class to guard state")
	check(worker.get_equipment_loadout().items.map(func(row: Dictionary): return row.resource_id) == ids,"interrupt retains all actual equipment identities")
	check(worker.max_health == 125.0 and worker.health == 120.25,"local fixture protection preserves missing fractional HP")
	check(worker._feedback.equipment_effects_started == 1,"paid arrival starts one class-neutral equipment cue")
	check(publication_errors == 0,"synchronous equipment observers see valid class ownership")
	check(worker.get_node("WornHead").visible and not worker.get_node("Shield").visible,"only physically owned head slot appears, no free shield")
	check(worker.get_node("Sword").mesh is ArrayMesh and worker.get_node("Sword").mesh.get_aabb().size.y > 1.6,"authored long weapon attaches to existing rig")
	var details := preload("res://scripts/ui/unit_selection_details.gd").capture([worker])
	check("Halabardnik" in preload("res://scripts/ui/first_game_help.gd").worker_reason(worker) and "wyposażenie" in preload("res://scripts/ui/first_game_help.gd").worker_reason(worker),"work explanation identifies the actual melee class and its whole equipment")
	check("Halabardnik" in details.text and "Halabarda testowa" in details.tooltip,"inspector shows correct class and owned semantic weapon")
	worker.automatic_targeting = false
	var cell := worker.current_cell
	check(world.execute_game_command(world.make_game_command(Cmd.Kind.DEFEND,[id],cell)).accepted == 1,"shared command boundary accepts paid melee class")
	var selected: Array[WorkerAI] = [worker]
	scene.get_node("PlayerController").set_selected_workers(selected)
	await process_frame
	var hud: MainHUD = scene.get_node("PlayerController")._hud
	check(hud.selection_class_buttons[WorkerAI.Role.HALBERDIER].visible,"class selector becomes available only for a live owned polearm soldier")
	check(not hud.unit_orders_panel._buttons[Cmd.Kind.DEFEND].disabled,"military order controls accept the selected non-knight class")
	var checkpoint := world.serialize()
	var index: int = checkpoint.workers.find_custom(func(row: Dictionary): return row.entity_id == id)
	check(Validator.validate(checkpoint) == OK and checkpoint.worker_roles_version == 1,"explicit extended-role header validates physical manifest")
	for corruption in range(9):
		var bad := checkpoint.duplicate(true)
		match corruption:
			0: bad.erase("worker_roles_version")
			1: bad.worker_roles_version = true
			2: bad.worker_roles_version = 2
			3: bad.workers[index].role = 2
			4: bad.workers[index].role = 1
			5: bad.workers[index].equipment_loadout.items.pop_back()
			6: bad.workers[index].equipment_loadout.items[1].resource_id = ids[0]
			7: bad.workers[index].erase("equipment_loadout")
			8: bad.workers[index].equipment_loadout.key = Equipment.KNIGHT_KEY
		check(world.deserialize(bad) == ERR_FILE_CORRUPT and is_instance_valid(worker),"bad class/ownership rejects before teardown %d"%corruption)
	check(world.deserialize(checkpoint) == OK,"valid extended melee checkpoint restores")
	worker = world.resolve_entity(id) as WorkerAI
	check(worker.role == WorkerAI.Role.HALBERDIER and worker.unit_order.kind == Orders.Kind.DEFEND and worker.health == 120.25 and worker.get_equipment_resource_id() == ids[0],"load preserves class/order/health/original weapon identity")
	check(worker.get_node("WornHead").visible and not worker.get_node("Shield").visible,"load rebuilds only owned slots")
	var next_id: int = world._entity_registry.next_id
	var child_count := worker.get_child_count()
	var owned := worker.get_equipment_loadout()
	for refresh in range(12): worker._apply_role_visual()
	check(world._entity_registry.next_id == next_id and worker.get_child_count() == child_count and worker.get_equipment_loadout() == owned,"repeated class visuals do not allocate IDs or duplicate nodes/ownership")
	worker.set_physics_process(false)
	var enemy_cell := Vector3i(-1,-1,-1)
	var nav := world.get_node("VoxelPathfinder") as VoxelPathfinder
	for direction: Vector3i in VoxelPathfinder.CARDINAL:
		if nav.can_step(worker.current_cell,worker.current_cell+direction): enemy_cell = worker.current_cell+direction;break
	check(enemy_cell.x >= 0,"fixture has an adjacent contact")
	world.get_enemy_spawner().spawn_cell = enemy_cell
	var enemy := world.get_enemy_spawner().spawn_enemy()
	enemy.set_physics_process(false)
	check(enemy._is_knight(worker),"enemy recognizes hostile non-knight melee soldier")
	var hp := worker.health
	check(enemy._tick_combat(enemy.melee_attack_seconds) and worker.health == hp-enemy.melee_damage,"ordinary hostile scan hits new paid class")
	check(world.execute_game_command(world.make_game_command(Cmd.Kind.ATTACK,[id],Vector3i.ZERO,world.get_entity_id(enemy))).accepted == 1,"manual attack routes through ordinary command validation")
	worker._knight_target = weakref(enemy)
	var messages: Array[String] = []
	worker.status_changed.connect(func(message: String): messages.append(message))
	var enemy_hp := enemy.health
	worker._tick_knight(worker.knight_attack_seconds)
	check(enemy.health == enemy_hp-worker.knight_damage,"local authored melee executor delivers a real contact")
	check(messages.any(func(message: String): return "walczę wręcz" in message) and not messages.any(func(message: String): return "mieczem" in message),"class-neutral melee status does not describe a polearm as a sword")
	if DisplayServer.get_name() != "headless":
		root.size = Vector2i(1280,720)
		world.visual_feedback_enabled = true
		scene.get_node("CameraBase").set_process(false)
		var camera := scene.get_node("CameraBase/CameraElevation/Camera3D") as Camera3D
		camera.global_position = worker.global_position+Vector3(4,5,6)
		camera.look_at(worker.global_position)
		var selection: Array[WorkerAI] = [worker]
		scene.get_node("PlayerController").set_selected_workers(selection)
		await process_frame
		await RenderingServer.frame_post_draw
		for scale_value in [0.75,1.0,1.25,1.5]:
			var preferences: Dictionary = get_root().get_node("SettingsManager").get_settings()
			preferences.ui_scale = scale_value
			get_root().get_node("SettingsManager").apply_settings(preferences,false)
			await process_frame
			await process_frame
			var button: Button = hud.selection_class_buttons[WorkerAI.Role.HALBERDIER]
			check(root.get_visible_rect().encloses(button.get_global_rect()) and root.get_visible_rect().encloses(hud.unit_orders_panel.get_global_rect()),"class button and inspector fit viewport at scale%s"%scale_value)
			var controller := scene.get_node("PlayerController") as PlayerController
			controller.clear_selection()
			for layout_frame in range(3): await process_frame
			var point := button.get_global_rect().get_center()
			var motion := InputEventMouseMotion.new()
			motion.position = point
			motion.global_position = point
			root.push_input(motion,true)
			await process_frame
			for pressed in [true,false]:
				var event := InputEventMouseButton.new()
				event.button_index = MOUSE_BUTTON_LEFT
				event.pressed = pressed
				event.position = point
				event.global_position = point
				root.push_input(event,true)
				await process_frame
			check(controller.selected_workers.size() == 1 and controller.selected_workers[0] == worker,"real scaled class button selects paid soldier at scale%s"%scale_value)
		check(root.get_texture().get_image().save_png("res://output/halberdier-loadout.png") == OK,"GPU captures paid class and inspector")
	check(world.deserialize(checkpoint) == OK,"restore original owned kit for return")
	worker = world.resolve_entity(id) as WorkerAI
	world.get_debris_pool().activations_per_frame = 0
	check(worker.command_return_work() and worker.role == WorkerAI.Role.CIVILIAN and worker.max_health == 100.0 and worker.health == 95.25,"return removes only actual equipment bonus")
	var returned := world.serialize()
	for original: int in ids: check(returned.debris.filter(func(row: Dictionary): return row.resource_id == original).size() == 1,"return drops each original ID exactly once %d"%original)
	check(worker.command_return_work() and world.serialize().debris.size() == returned.debris.size(),"repeated return cannot duplicate class equipment")
	check(world.deserialize(checkpoint) == OK,"restore paid class for death")
	worker = world.resolve_entity(id) as WorkerAI
	world.get_debris_pool().activations_per_frame = 0
	world.visual_feedback_enabled = true
	world._feedback_budget = 20
	var death_next: int = world._entity_registry.next_id
	worker.take_damage(10000)
	var ghosts := world.get_node("Effects").get_children().filter(func(child): return child.get_script() == preload("res://scripts/combat/unit_death_visual.gd"))
	check(ghosts.size() == 1 and ghosts[0].get_node("Sword").mesh is ArrayMesh and ghosts[0].get_node("WornHead").visible,"death copy preserves complete polearm and actually owned head model")
	check(world._entity_registry.next_id == death_next and ghosts[0].find_children("*","CollisionObject3D",true,false).is_empty(),"class death copy has no IDs or authoritative colliders")
	var dead := world.serialize()
	for original: int in ids: check(dead.debris.filter(func(row: Dictionary): return row.resource_id == original).size() == 1,"death drops each original ID exactly once %d"%original)
	check(world.deserialize(dead) == OK,"dead extended class with no remaining owner restores")
	scene.free()
	print("%s: halberdier loadout physics (%d checks, %d failures)."%["PASS" if failures == 0 else "FAIL",checks,failures])
	quit(0 if failures == 0 else 1)
