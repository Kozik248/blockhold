extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const Data = preload("res://tests/archer_fixture.gd")
var _fixture:Variant = Data
var _ranged_role:int = WorkerAI.Role.ARCHER
var _weapon_surfaces:int = 5
var _paid_materials:Array[int] = [35,33,36]
var _class_label:String = "Archer"
var _png_name:String = "archer-projectile.png"
const C = preload("res://scripts/economy/block_catalog.gd")
const Cmd = preload("res://scripts/system/game_command.gd")
const Validator = preload("res://scripts/system/save_state_validator.gd")
const Contact = preload("res://scripts/combat/projectile_contacts.gd")
var checks := 0
var failures := 0
var publication_errors := 0
func _initialize() -> void: call_deferred("run")
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: "+message)
func until(condition: Callable, seconds: float = 65.0) -> bool:
	for frame in range(ceili(seconds*60.0)):
		if condition.call(): return true
		await physics_frame
	return bool(condition.call())
func occurrences(snapshot: Dictionary, id: int) -> int:
	var count := 0
	for worker: Dictionary in snapshot.workers:
		for item: Dictionary in worker.get("equipment_loadout",{}).get("items",[]):
			if item.resource_id == id: count += 1
	for item: Dictionary in snapshot.get("projectiles",[]):
		if item.resource_id == id: count += 1
	for item: Dictionary in snapshot.debris:
		if item.resource_id == id: count += 1
	return count
func run() -> void:
	var scene := Fixture.create(self,true)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var installed:bool = bool(_fixture.install())
	check(installed,"install authored optional ranged fixture, preserving default products")
	if not installed:
		scene.free()
		print("FAIL: %s optional fixture is not supported by current role/catalog policy" % _class_label)
		quit(1)
		return
	var rack := world.get_weapon_rack()
	rack.cell = Vector3i(7,0,3)
	rack.set_active(true)
	check(world.execute_game_command(world.make_game_command(Cmd.Kind.SET_RACK_LOADOUT,[],Vector3i.ZERO,world.get_entity_id(rack),0,{"key":_fixture.KEY})).accepted == 1,"normal command selects physical single-round kit")
	for index in range(3): world._register_block(Vector3i(3+index*3,0,6),C.BlockType.STOCKPILE,0,C.BlockType.WOOD_PLANK)
	Fixture.sync(world)
	var ids: Array[int] = []
	for index in range(3):
		var body := world.deposit_resource(_paid_materials[index] as C.BlockType,Vector3i(3+index*3,0,6))
		check(body != null,"stored original physical resource %d"%index)
		if body != null: ids.append(body.resource_id)
	var worker := world.get_workers()[0] as WorkerAI
	var worker_id := world.get_entity_id(worker)
	worker.move_speed = 5.0
	worker.autonomy_enabled = true
	worker.take_damage(4.75)
	rack.equipment_changed.connect(func():
		if Validator.validate(world.serialize()) != OK: publication_errors += 1)
	check(await until(func(): return rack._loadout_items.size() >= 1),"first real delivery arrives")
	check(not rack.has_equipment() and not worker.request_rearm(rack),"partial bow/head/round grants no class or free ammo")
	check(await until(func(): return rack.has_equipment()),"native logistics deliver all three original resources")
	check(world.execute_game_command(world.make_rearm_command(worker,rack)).accepted == 1,"normal command reserves actual paid kit")
	check(await until(func(): return worker.role == _ranged_role),"physical arrival equips optional ranged class")
	check(worker.get_equipment_loadout().items.map(func(item: Dictionary): return item.resource_id) == ids,"equipped bow, head and ammunition retain original IDs")
	check(worker.health == 120.25 and worker.max_health == 125.0,"equipping preserves missing fractional HP")
	check(worker.get_node("Sword").mesh is ArrayMesh and worker.get_node("Sword").mesh.get_surface_count() == _weapon_surfaces,"original shared bow and cord follow the existing rig")
	check(publication_errors == 0,"equipment observers see complete valid physical ownership")
	worker.automatic_targeting = false
	worker.set_physics_process(false)
	world.get_enemy_spawner().spawn_cell = Vector3i(7,0,9)
	var enemy := world.get_enemy_spawner().spawn_enemy()
	check(enemy != null,"real hostile spawns within authored range")
	if enemy == null:
		scene.free()
		quit(1)
		return
	enemy.set_physics_process(false)
	var enemy_id := world.get_entity_id(enemy)
	var enemy_health := enemy.health
	var loaded := world.serialize()
	check(loaded.projectile_state_version == 1 and loaded.projectiles.is_empty() and Validator.validate(loaded) == OK,"loaded optional class checkpoint has explicit new schema and no free projectile")
	worker._feedback.attack_contact.connect(func():
		if Validator.validate(world.serialize()) != OK: publication_errors += 1)
	check(world.execute_game_command(world.make_game_command(Cmd.Kind.ATTACK,[worker_id],Vector3i.ZERO,enemy_id)).accepted == 1,"real player Attack enters authoritative ranged execution")
	worker.set_physics_process(true)
	check(await until(func(): return world.projectiles.count() == 1,5.0),"actual physics launches one delivered physical arrow")
	worker.set_physics_process(false)
	var flying := world.serialize()
	check(enemy.health == enemy_health,"launch does not apply hitscan or melee damage")
	check(flying.projectiles.size() == 1 and flying.projectiles[0].resource_id == ids[2] and worker.get_equipment_loadout().items.size() == 2,"round transfers from equipment slot to one active projectile")
	check(occurrences(flying,ids[2]) == 1 and Validator.validate(flying) == OK and publication_errors == 0,"synchronous launch observer sees one owner and valid complete world")
	check(worker.health == 120.25 and worker.max_health == 125.0,"firing consumes no durable head protection or health")
	check("Amunicja: 0" in preload("res://scripts/ui/unit_selection_details.gd").capture([worker]).tooltip and "Amunicja: 0" in preload("res://scripts/ui/unit_selection_details.gd").capture([worker]).text,"visible inspector and tooltip report actual empty ammunition")
	var next_id: int = world._entity_registry.next_id
	var start: Vector3 = world.to_global(flying.projectiles[0].position)
	var finish := enemy.global_position+Vector3.UP*0.85
	var contact := Contact.trace(world,start,finish,[worker,enemy,enemy],worker_id,1,false)
	check(contact.valid and contact.kind == "actor" and contact.entity_id == enemy_id,"nearest mixed query sees mask-zero target capsule and ignores original shooter/duplicates")
	check(world._entity_registry.next_id == next_id,"read-only contact never registers or allocates IDs")
	paused = true
	var frozen: Array = world.projectiles.serialize()
	for frame in range(4): await process_frame
	check(world.projectiles.serialize() == frozen,"pause freezes live projectile and physical resource owner")
	paused = false
	for corruption in range(12):
		var bad := flying.duplicate(true)
		match corruption:
			0: bad.erase("projectile_state_version")
			1: bad.projectile_state_version = true
			2: bad.projectiles[0].resource_id = ids[0]
			3: bad.projectiles.append(bad.projectiles[0].duplicate(true))
			4: bad.projectiles[0].position = Vector3(NAN,2,2)
			5: bad.projectiles[0].profile.damage = INF
			6: bad.projectiles[0].material_key = "sword"
			7: bad.projectiles[0].source_faction = 3
			8: bad.projectiles[0].source_id = bad.entity_identity.next_id
			9: bad.workers[0].ranged_cooldown_remaining = -1.0
			10: bad.workers[0].equipment_loadout.items.pop_back()
			11: bad.projectiles[0].profile.damage_kind = 7
		check(world.deserialize(bad) == ERR_FILE_CORRUPT and is_instance_valid(worker) and is_instance_valid(enemy),"bad in-flight ownership/state rejects before teardown %d"%corruption)
	check(world.deserialize(flying) == OK,"valid in-flight checkpoint restores")
	worker = world.resolve_entity(worker_id) as WorkerAI
	enemy = world.resolve_entity(enemy_id) as EnemyAI
	worker.set_physics_process(false)
	enemy.set_physics_process(false)
	check(worker.role == _ranged_role and worker.get_equipment_loadout().items.size() == 2 and worker._ranged_remaining > 0.0,"load preserves unloaded class and cooldown instead of refilling")
	check(world.projectiles.count() == 1 and world.projectiles.serialize()[0].resource_id == ids[2],"load restores original single flying round")
	if DisplayServer.get_name() != "headless":
		for frame in range(4): await physics_frame
		world.set_physics_process(false)
		root.size = Vector2i(1280,720)
		scene.get_node("CameraBase").set_process(false)
		var camera := scene.get_node("CameraBase/CameraElevation/Camera3D") as Camera3D
		camera.global_position = worker.global_position+Vector3(6,4,6)
		camera.look_at(worker.global_position+Vector3(0,0.5,2.0))
		var selected: Array[WorkerAI] = [worker]
		scene.get_node("PlayerController").set_selected_workers(selected)
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		check(scene.get_node("MainHUD").selection_class_buttons[_ranged_role].visible,"GPU exposes live ranged class selector")
		var controller := scene.get_node("PlayerController") as PlayerController
		var hud := scene.get_node("MainHUD") as MainHUD
		var settings: Node = root.get_node("SettingsManager")
		for scale_value in [0.75,1.0,1.25,1.5]:
			var preferences: Dictionary = settings.get_settings()
			preferences.ui_scale = scale_value
			settings.apply_settings(preferences,false)
			await process_frame
			await process_frame
			var button: Button = hud.selection_class_buttons[_ranged_role]
			check(root.get_visible_rect().encloses(button.get_global_rect()) and root.get_visible_rect().encloses(hud.unit_orders_panel.get_global_rect()),"ranged selector and visible ammo inspector fit scale%s"%scale_value)
			controller.clear_selection()
			for frame in range(3): await process_frame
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
			check(controller.selected_workers.size() == 1 and controller.selected_workers[0] == worker,"real scaled ranged class click selects original soldier at%s"%scale_value)
		var preferences: Dictionary = settings.get_settings()
		preferences.ui_scale = 1.0
		settings.apply_settings(preferences,false)
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		check("Wojsko:" in scene.get_node("HUD/Panel/Text/TaskCounts").text,"general military count does not mislabel ranged class as Knight")
		check(root.get_texture().get_image().save_png("res://output/"+_png_name) == OK,"GPU captures actual bow, airborne original round and empty ammo inspector")
		world.set_physics_process(true)
	check(await until(func(): return world.projectiles.count() == 0,5.0),"native flight reaches actual hostile capsule")
	check(enemy.health == enemy_health-7.5,"impact applies one authored piercing hit through normal typed damage")
	var landed := world.serialize()
	check(occurrences(landed,ids[2]) == 1 and landed.debris.any(func(item: Dictionary): return item.resource_id == ids[2]),"impact returns original arrow to physical drop or pending pool exactly once")
	check(Validator.validate(landed) == OK,"post-impact world validates with unloaded gear and original recovered arrow")
	worker.set_physics_process(true)
	await create_timer(0.7).timeout
	check(enemy.health == enemy_health-7.5 and world.projectiles.count() == 0,"empty weapon cannot create another arrow or repeat contact damage")
	worker.set_physics_process(false)
	check(world.deserialize(flying) == OK,"restore in-flight fixture for shooter death")
	worker = world.resolve_entity(worker_id) as WorkerAI
	enemy = world.resolve_entity(enemy_id) as EnemyAI
	worker.set_physics_process(false)
	enemy.set_physics_process(false)
	worker.take_damage(10000)
	check(world.projectiles.count() == 1 and occurrences(world.serialize(),ids[2]) == 1,"shooter death preserves existing independent round without duplicating its inventory")
	check(await until(func(): return world.projectiles.count() == 0,5.0) and enemy.health == enemy_health-7.5,"already-fired arrow completes once after shooter death")
	var dead := world.serialize()
	for id: int in ids: check(occurrences(dead,id) == 1,"death and impact preserve original physical resource once %d"%id)
	check(Validator.validate(dead) == OK and world.deserialize(dead) == OK,"dead unloaded class and recovered arrow survive ordinary checkpoint")
	for scenario in ["gate","fast_gate","ally_blocks","ally_pass","miss","return_work","pool","tree"]:
		await combat_case(world,loaded,worker_id,enemy_id,ids,scenario)
	await recovery_cycle(world,loaded,worker_id,enemy_id,ids)
	scene.free()
	print("%s: %s projectile physics (%d checks, %d failures)."%["PASS" if failures == 0 else "FAIL",_class_label,checks,failures])
	quit(0 if failures == 0 else 1)

func combat_case(world: VoxelWorldManager, loaded: Dictionary, worker_id: int, enemy_id: int, ids: Array[int], scenario: String) -> void:
	var catalog:Dictionary = _fixture.catalog()
	if scenario == "fast_gate": catalog.equipment[3].projectile.speed = 500.0
	if scenario == "ally_pass": catalog.equipment[3].projectile.allow_ally_pass = true
	check(preload("res://scripts/economy/equipment_catalog.gd").load_data(catalog),"install explicit fixture variant "+scenario)
	check(world.deserialize(loaded) == OK,"restore actually paid loaded round for "+scenario)
	var worker := world.resolve_entity(worker_id) as WorkerAI
	var enemy := world.resolve_entity(enemy_id) as EnemyAI
	worker.set_physics_process(false)
	enemy.set_physics_process(false)
	var enemy_health := enemy.health
	var ally: WorkerAI
	if scenario in ["ally_blocks","ally_pass"]:
		ally = Fixture.extra_worker(world,Vector3i(7,0,6))
		ally.autonomy_enabled = false
	var gate := Vector3i(7,1,6)
	if scenario in ["gate","fast_gate"]:
		world._register_block(gate,C.BlockType.GATE,0,C.BlockType.WOOD_PLANK,[6,6,6])
		Fixture.sync(world)
		check(world.execute_game_command(world.make_world_command(Cmd.Kind.SET_GATE_OPEN,gate,{"open":true})).accepted == 1,"ordinary command opens launch portal "+scenario)
	check(world.execute_game_command(world.make_game_command(Cmd.Kind.ATTACK,[worker_id],Vector3i.ZERO,enemy_id)).accepted == 1,"ordinary Attack for "+scenario)
	worker.set_physics_process(true)
	check(await until(func(): return world.projectiles.count() == 1,5.0),"native single round launches for "+scenario)
	worker.set_physics_process(false)
	if scenario in ["gate","fast_gate"]:
		check(world.execute_game_command(world.make_world_command(Cmd.Kind.SET_GATE_OPEN,gate,{"open":false})).accepted == 1,"gate closes after launch before swept contact "+scenario)
	if scenario == "miss": enemy.despawn()
	if scenario == "return_work":
		check(world.execute_game_command(world.make_game_command(Cmd.Kind.RETURN_WORK,[worker_id])).accepted == 1 and worker.role == WorkerAI.Role.CIVILIAN,"return command relinquishes durable gear while existing arrow stays independent")
		worker.autonomy_enabled = false
	if scenario == "pool": world.get_debris_pool().activations_per_frame = 0
	if scenario == "tree":
		check(world.spawn_tree(Vector3i(7,0,6)) != null,"actual tree appears after launch as solid cover")
	check(await until(func(): return world.projectiles.count() == 0,6.0),"one physical round settles for "+scenario)
	if scenario != "miss":
		var expected := enemy_health-(7.5 if scenario in ["ally_pass","return_work","pool"] else 0.0)
		check(enemy.health == expected,"nearest real cover/faction policy controls damage for "+scenario)
	if is_instance_valid(ally): check(ally.health == ally.max_health,"friendly blocker receives no hostile damage "+scenario)
	var snapshot := world.serialize()
	for id: int in ids: check(occurrences(snapshot,id) == 1,"physical identity retained once for %s/%d"%[scenario,id])
	check(Validator.validate(snapshot) == OK,"settled world checkpoint validates for "+scenario)
	if scenario == "pool": world.get_debris_pool().activations_per_frame = 12

func recovery_cycle(world: VoxelWorldManager, loaded: Dictionary, worker_id: int, enemy_id: int, ids: Array[int]) -> void:
	check(preload("res://scripts/economy/equipment_catalog.gd").load_data(_fixture.catalog()) and world.deserialize(loaded) == OK,"restore actually paid original round for repeated physical logistics cycle")
	var worker := world.resolve_entity(worker_id) as WorkerAI
	var enemy := world.resolve_entity(enemy_id) as EnemyAI
	enemy.set_physics_process(false)
	check(world.execute_game_command(world.make_game_command(Cmd.Kind.ATTACK,[worker_id],Vector3i.ZERO,enemy_id)).accepted == 1,"normal first Attack in recovery cycle")
	worker.set_physics_process(true)
	check(await until(func(): return world.projectiles.count() == 1,5.0),"first original arrow launches in recovery cycle")
	worker.set_physics_process(false)
	check(await until(func(): return world.projectiles.count() == 0,5.0) and enemy.health == 72.5,"first real hit recovers original round before rearming")
	enemy.despawn()
	check(world.execute_game_command(world.make_game_command(Cmd.Kind.RETURN_WORK,[worker_id])).accepted == 1 and worker.role == WorkerAI.Role.CIVILIAN,"normal return releases original bow and head equipment for logistics")
	worker.set_physics_process(true)
	var rack := world.get_weapon_rack()
	var supplied := await until(func(): return rack.has_equipment(),65.0)
	check(supplied,"native civilian logistics retrieve recovered arrow and durable gear into the same rack")
	if not supplied:
		print("TRACE recovery rack=",rack.get_equipment_loadout()," worker=",worker.current_cell," state=",worker.state," cargo=",worker.carried_material)
		return
	check(rack.get_equipment_loadout().items.map(func(item: Dictionary): return item.resource_id) == ids,"second complete rack contains exactly the three original physical IDs")
	check(world.execute_game_command(world.make_rearm_command(worker,rack)).accepted == 1,"normal command reserves recovered kit again")
	check(await until(func(): return worker.role == _ranged_role,30.0),"native second equipment arrival restores paid ranged class")
	worker.set_physics_process(false)
	check(worker.get_equipment_loadout().items.map(func(item: Dictionary): return item.resource_id) == ids,"no replacement resource is allocated for second round")
	var armed := world.serialize()
	for id: int in ids: check(occurrences(armed,id) == 1,"rearmed original identity remains exclusive %d"%id)
	world.get_enemy_spawner().spawn_cell = Vector3i(7,0,9)
	var second := world.get_enemy_spawner().spawn_enemy()
	check(second != null,"fresh real hostile for second recovered shot")
	if second == null: return
	second.set_physics_process(false)
	check(world.execute_game_command(world.make_game_command(Cmd.Kind.ATTACK,[worker_id],Vector3i.ZERO,world.get_entity_id(second))).accepted == 1,"normal second Attack after real resupply")
	worker.set_physics_process(true)
	check(await until(func(): return world.projectiles.count() == 1,5.0),"same physical arrow launches a second time only after actual retrieval and rearm")
	worker.set_physics_process(false)
	check(await until(func(): return world.projectiles.count() == 0,5.0) and second.health == 72.5,"second actual hit uses recovered ammunition once")
	var settled := world.serialize()
	for id: int in ids: check(occurrences(settled,id) == 1,"second recovery retains original identity once %d"%id)
	check(Validator.validate(settled) == OK,"repeated physical ammunition cycle produces a valid checkpoint")
