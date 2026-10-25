extends SceneTree
## End-to-end logistics under real Jolt physics. No manually frozen bodies,
## forced sleep, synthetic deposits or direct worker ticks: AI carries supplies.
## --headless --path . --script res://tests/forge_physics_test.gd

const Catalog = preload("res://scripts/economy/block_catalog.gd")
const Integrity = preload("res://scripts/world/structural_integrity_manager.gd")
const Worker = preload("res://scripts/ai/worker_ai.gd")
const Tasks = preload("res://scripts/ai/task_manager.gd")
const TREE := Vector3i(7, 0, 4)
const ORE := Vector3i(9, 1, 5)
const CHOPPING := Vector3i(6, 1, 7)
const FORGE := Vector3i(8, 1, 7)
const RACK := Vector3i(10, 1, 7)

var _checks := 0
var _failures := 0
var _scene: Node
var _world: Node
var _worker: Node
var _manager: Node
var _inventory: Node
var _loose_spawned: Dictionary = {}
var _capture := false


func _initialize() -> void:
	_capture = "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless"
	if _capture:
		root.size = Vector2i(1280, 800)
	# Four times faster wall-clock execution, while Jolt still advances in
	# normal 1/60-second simulation steps (4 / 240).
	Engine.physics_ticks_per_second = 240
	Engine.time_scale = 4.0
	call_deferred("_run")


func _run() -> void:
	_setup()
	await _economy_to_military()
	_scene.free()
	if _failures == 0:
		print("PASS: forge physical economy suite (%d checks)." % _checks)
	else:
		printerr("FAIL: forge physical economy: %d failed / %d checks." % [_failures, _checks])
	quit(0 if _failures == 0 else 1)


func _check(condition: bool, label: String) -> bool:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: " + label)
	return condition


func _setup() -> void:
	_scene = load("res://scenes/main.tscn").instantiate()
	_world = _scene.get_node("VoxelWorldManager")
	_world.preset = 3
	_world.enable_controls = false
	root.add_child(_scene)
	_worker = _world.get_node("WorkerAI")
	_worker.move_speed = 8.0
	_manager = _world.get_node("TaskManager")
	_inventory = _world.get_warehouse()
	_world.get_enemy_spawner().spawning_enabled = false
	_scene.get_node("PlayerController").set_physics_process(false)
	_scene.get_node("CameraBase").controls_enabled = false
	if _capture:
		_scene.get_node("CameraBase").set_view(_world.to_global(Vector3(7.5, -2.5, 6.5)), 40.0, -45.0, 22.0, true)
	_world.voxels[Integrity.index_of(TREE)] = Catalog.BlockType.DIRT
	# A pallet stores exactly one type, so this full military economy needs
	# separate real plates for stone/logs/planks/ore (all deliveries remain AI).
	for cell in [Vector3i(4, 0, 2), Vector3i(2, 0, 4), Vector3i(4, 0, 4)]:
		_world._register_block(cell, Catalog.BlockType.STOCKPILE, 0, Catalog.BlockType.WOOD_PLANK)
	_world._rebuild_static()
	_world.get_node("VoxelPathfinder").rebuild(_world.voxels)
	_world.spawn_tree(TREE)
	_world.get_node("Debris").child_entered_tree.connect(_observe_spawn)
	for index in range(3):
		var point := Vector3(4.5 + index * 0.6, 2.8, 3.5)
		var body: Node = _world.spawn_debris(Catalog.BlockType.STONE, _world.to_global(point))
		_check(not body.sleeping and not body.stored, "starter stone begins as an awake falling body")
	_check(_inventory.total_count() == 0, "ready stockpile starts without fabricated inventory")
	_check(_world.get_weapon_rack().charges == 0, "legacy equipment also starts empty")


func _observe_spawn(body: Node) -> void:
	if not body.stored:
		var material: Catalog.BlockType = body.material_id as Catalog.BlockType
		_loose_spawned[material] = int(_loose_spawned.get(material, 0)) + 1


func _until(predicate: Callable, stage: String, frames := 3600) -> bool:
	for frame in range(frames):
		await physics_frame
		if predicate.call():
			print("PHYSICS: " + stage)
			return true
	printerr("TIMEOUT %s: worker state=%d cell=%s cargo=%d task=%s stock=%s" % [
		stage, _worker.state, _worker.current_cell, _worker.carried_material,
		_worker.current_task, _inventory.count_by_material()])
	printerr("QUEUE: ", _manager.tasks)
	for body: Node in _world.get_node("Debris").get_children():
		if not body.picked_up and body.stored:
			printerr("STORED ", body.material_id, " sleeping=", body.sleeping, " point=", _world.to_local(body.global_position),
				" access=", _inventory.get_access_cell(Vector3i(2, 0, 2), _worker.current_cell, body))
	return false


func _physical_count(material: Catalog.BlockType) -> int:
	var count := 0
	for body: Node in _world.get_node("Debris").get_children():
		if not body.is_queued_for_deletion() and not body.picked_up and body.material_id == material:
			count += 1
	return count


func _haul_for_sword() -> bool:
	for task: Dictionary in _manager.tasks:
		if task.type != Tasks.TaskType.HAUL:
			continue
		var body: Node = _manager.get_resource(task)
		if body != null and body.material_id == Catalog.BlockType.SWORD and body.sleeping:
			return true
	return false


func _economy_to_military() -> void:
	if not _check(await _until(func(): return _inventory.material_count(Catalog.BlockType.STONE) == 3,
		"falling stone settles and all three pieces are hauled"),
		"Jolt and autonomous HAUL turn three loose stones into three real stored pieces"):
		return
	_check(_world.place_blueprint(CHOPPING, Catalog.BlockType.CHOPPING_BLOCK), "player orders a stone-cost chopping block")
	if not _check(await _until(func(): return _world.get_voxel_material(CHOPPING) == Catalog.BlockType.CHOPPING_BLOCK,
		"chopping block built"), "worker builds chopping block from one stored stone"):
		return
	_check(_physical_count(Catalog.BlockType.STONE) == 2, "chopping block consumes exactly one of the starting stones")
	_check(_world.request_chop(_world.tree_at(TREE)), "player orders actual tree chopping")
	if not _check(await _until(func(): return _inventory.material_count(Catalog.BlockType.WOOD_LOG) == 3,
		"three logs produced, settled and hauled"), "tree supplies three physical logs through normal hauling"):
		return
	_check(_world.tree_at(TREE) == null and _loose_spawned.get(Catalog.BlockType.WOOD_LOG, 0) == 3,
		"one removed tree generated exactly three original logs")
	_check(_world.request_craft(CHOPPING), "player orders one plank batch")
	if not _check(await _until(func(): return _inventory.material_count(Catalog.BlockType.WOOD_PLANK) == 2,
		"two planks produced, settled and hauled"), "chopping converts one stored log to two real stored planks"):
		return
	_check(_loose_spawned.get(Catalog.BlockType.WOOD_PLANK, 0) == 2 and _physical_count(Catalog.BlockType.WOOD_LOG) == 2,
		"plank crafting conserves one input and two outputs")
	_check(_world.place_blueprint(FORGE, Catalog.BlockType.FORGE), "player orders a two-stone forge")
	if not _check(await _until(func(): return _world.get_voxel_material(FORGE) == Catalog.BlockType.FORGE,
		"forge built through two stone deliveries"), "worker completes forge using both remaining stones"):
		return
	_check(_physical_count(Catalog.BlockType.STONE) == 0, "no original stone remains after chopping block and forge construction")
	_check(_world.place_blueprint(RACK, Catalog.BlockType.WEAPON_RACK), "player orders a plank-cost weapon rack")
	if not _check(await _until(func(): return _world.get_voxel_material(RACK) == Catalog.BlockType.WEAPON_RACK,
		"empty weapon rack built"), "worker builds a weapon rack with one plank"):
		return
	var rack: Node = _world._additional_racks[0]
	_check(rack.charges == 0 and _physical_count(Catalog.BlockType.WOOD_PLANK) == 1,
		"new rack has no free equipment and leaves exactly one plank for the sword")
	_check(not _worker.request_rearm(rack), "empty completed rack refuses free knight promotion")
	_check(_world.request_mine(ORE), "player orders extraction of a real ore voxel")
	_worker.command_assign_marker(_world.get_task_markers()[0])
	if not _check(await _until(func(): return _inventory.material_count(Catalog.BlockType.ORE) == 1,
		"ore mined, settled and hauled"), "mining supplies a stored physical ore chunk"):
		return
	_check(_world.get_voxel_material(ORE) == Catalog.BlockType.AIR and _loose_spawned.get(Catalog.BlockType.ORE, 0) == 1,
		"one mined ore voxel creates one input without duplication")
	_check(await _order_sword(), "player orders one sword batch")
	if not _check(await _until(func(): return _worker.current_task.get("delivered", []).size() == 1,
		"ore physically delivered to the forge"), "first courier trip deposits ore before any plank pickup"):
		return
	_check(_worker.carried_material == Catalog.BlockType.AIR and _physical_count(Catalog.BlockType.WOOD_PLANK) == 1,
		"worker returns empty-handed while the second ingredient remains in storage")
	if not _check(await _until(func(): return _worker.state == Worker.State.WORKING \
		and _worker.current_task.get("type", -1) == Tasks.TaskType.CRAFT_SWORD,
		"plank physically delivered and forging starts"), "both real courier trips finish before WORKING begins"):
		return
	_check(_worker.current_task.get("delivered", []) == [Catalog.BlockType.ORE, Catalog.BlockType.WOOD_PLANK]
		and _worker.carried_material == Catalog.BlockType.AIR, "forge owns precisely the two delivered ingredients")
	if not _check(await _until(func(): return _physical_count(Catalog.BlockType.SWORD) == 1,
		"sword forged"), "two seconds of forging create one physical sword"):
		return
	_worker.autonomy_enabled = false
	_check(_loose_spawned.get(Catalog.BlockType.SWORD, 0) == 1 and _physical_count(Catalog.BlockType.ORE) == 0
		and _physical_count(Catalog.BlockType.WOOD_PLANK) == 0, "sword production consumes both inputs exactly once")
	if not _check(await _until(_haul_for_sword, "sword settles and registers HAUL"),
		"new sword settles through Jolt and automatically enters the haul queue"):
		return
	_worker.autonomy_enabled = true
	if not _check(await _until(func(): return rack.charges == 1,
		"sword delivered into weapon rack"), "civilian delivers a physical sword through SUPPLY_RACK"):
		return
	_check(_physical_count(Catalog.BlockType.SWORD) == 0 and _worker.carried_material == Catalog.BlockType.AIR,
		"rack charge replaces the physical sword rather than duplicating it")
	await _screenshot("res://output/forge-ready.png")
	_check(await _equip(rack), "filled rack accepts the promotion command")
	if not _check(await _until(func(): return _worker.role == Worker.Role.KNIGHT,
		"civilian arrives and equips the sword"), "worker becomes a knight after reaching the supplied rack"):
		return
	_check(rack.charges == 0 and _physical_count(Catalog.BlockType.SWORD) == 0,
		"one promotion consumes exactly one delivered sword")
	var pending := 0
	for task: Dictionary in _manager.tasks:
		if task.type == Tasks.TaskType.SUPPLY_RACK and task.state == Tasks.TaskState.PENDING:
			pending += 1
	_check(pending == 1, "consumed rack immediately requests exactly one replacement sword")
	_check(_physical_count(Catalog.BlockType.WOOD_LOG) == 2 and _loose_spawned.get(Catalog.BlockType.SWORD, 0) == 1,
		"full military economy ends with two unused logs and exactly one forged sword spent")
	await _screenshot("res://output/forge-knight.png")


func _order_sword() -> bool:
	if not _capture:
		return _world.request_craft(FORGE)
	# Renderowana próba przechodzi przez prawdziwe GUI oraz raycast LPM.
	_world.enable_controls = true
	var player: Node = _scene.get_node("PlayerController")
	player.set_physics_process(true)
	var hud: Node = _scene.get_node("MainHUD")
	await _click(hud._tool_buttons[MainHUD.CRAFT].get_global_rect().get_center())
	var camera: Camera3D = root.get_camera_3d()
	await _click(camera.unproject_position(_world.to_global(Vector3(FORGE) + Vector3(0.5, 1.001, 0.5))))
	for task: Dictionary in _manager.tasks:
		if task.type == Tasks.TaskType.CRAFT_SWORD and task.target_cell == FORGE:
			return true
	return false


func _equip(rack: Node) -> bool:
	if not _capture:
		return _worker.request_rearm(rack)
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_F
		event.physical_keycode = KEY_F
		event.pressed = pressed
		root.push_input(event, true)
		await process_frame
	await physics_frame
	return _worker.state == Worker.State.EQUIPPING or _worker.role == Worker.Role.KNIGHT


func _click(point: Vector2) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = point
		event.global_position = point
		event.pressed = pressed
		root.push_input(event, true)
		await process_frame
	await physics_frame
	await physics_frame


func _screenshot(path: String) -> void:
	if not _capture:
		return
	# Odczekaj pełną klatkę UI: frame_post_draw rozpoczętej klatki może
	# jeszcze zawierać obraz sprzed zmiany roli i licznika nowych zadań.
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)
	print("CAPTURE: " + path)
