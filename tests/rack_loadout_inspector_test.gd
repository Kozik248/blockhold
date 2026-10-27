extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const Data = preload("res://tests/equipment_loadout_fixture.gd")
const Equipment = preload("res://scripts/economy/equipment_catalog.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("_run")
func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: "+label)
func _click(point: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	root.push_input(motion,true)
	for down: bool in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		event.pressed = down
		root.push_input(event,true)
	await process_frame
	await physics_frame
	await process_frame
func _key(code: Key) -> void:
	for down: bool in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		var popup: PopupMenu = current_scene.get_node("PlayerController/RackLoadoutTool").choices.get_popup()
		event.window_id = popup.get_window_id()
		Input.parse_input_event(event)
		await process_frame
	await process_frame
func _run() -> void:
	root.size = Vector2i(1280,720)
	var scene := Fixture.create(self)
	current_scene = scene
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	var player := scene.get_node("PlayerController") as PlayerController
	var hud := scene.get_node("MainHUD") as MainHUD
	var tool := player.get_node("RackLoadoutTool")
	tool.set_physics_process(false)
	_check(Data.install(),"fixture catalog installs")
	var definitions := Equipment.all_definitions()
	definitions[0].name = "mutated"
	_check(Equipment.all_definitions()[0].name != "mutated","catalog UI returns detached stable definitions")
	var rack := world.get_weapon_rack()
	rack.set_active(true)
	var before_id := world._entity_registry.next_id
	var before_command := world._next_command_id
	_check(tool.open_for(rack) and tool.panel.visible,"owned empty rack opens inspector")
	for index in range(4): tool._refresh()
	_check(world._entity_registry.next_id == before_id and world._next_command_id == before_command,"inspection allocates no entity/resource/command ID")
	_check(tool.choices.item_count == 2 and tool.requirements.text.contains("miecz"),"catalog choices and semantic item names appear")
	tool.choices.select(tool._keys.find(Data.KEY))
	tool.choices.item_selected.emit(tool.choices.selected)
	_check(tool.requirements.text.contains("Tarcza testowa") and tool.requirements.text.contains("Hełm testowy") and not tool.apply.disabled,"selected kit shows all requirements")
	tool.apply.pressed.emit()
	_check(rack.loadout_key == Equipment.KNIGHT_KEY and tool.pending.size() == 1,"UI queues command without immediate state mutation")
	var unrelated := world.make_game_command(GameCommand.Kind.SET_RACK_LOADOUT,[],Vector3i.ZERO,world.get_entity_id(rack),0,{"key":Equipment.KNIGHT_KEY})
	_check(world.execute_game_command(unrelated).accepted == 1,"an intervening valid order can advance sequence")
	tool._physics_process(0.0)
	_check(rack.loadout_key == Data.KEY and rack._loadout_items.is_empty() and rack.charges == 0,"physics applies kit without granting items")
	var item := {"slot":"weapon","item":"sword","resource_id":world.reserve_resource_id()}
	rack._loadout_items = [item]
	tool._refresh()
	_check(tool.choices.disabled and tool.apply.disabled and tool.status.text.contains("1/3"),"partial kit locks change and shows actual delivered count")
	var kept_id := int(item.resource_id)
	tool.choices.select(tool._keys.find(Equipment.KNIGHT_KEY))
	tool._queue()
	_check(tool.pending.is_empty() and rack._loadout_items[0].resource_id == kept_id,"locked handler cannot discard physical partial kit")
	rack.reset_inventory()
	var worker := world.get_workers()[0] as WorkerAI
	rack._equipment_owner = weakref(worker)
	tool.open_for(rack)
	_check(tool.choices.disabled and tool.apply.disabled,"reservation locks even empty rack")
	rack._equipment_owner = null
	tool.open_for(rack)
	tool.choices.select(tool._keys.find(Data.KEY))
	tool._queue()
	scene.get_node("GameFlowManager").pause_game()
	scene.get_node("GameFlowManager").resume_game()
	tool._physics_process(0.0)
	_check(tool.pending.is_empty() and not tool.panel.visible and rack.loadout_key == Equipment.KNIGHT_KEY,"pause discards queued change")
	tool.open_for(rack)
	tool.choices.select(tool._keys.find(Data.KEY))
	tool._queue()
	root.focus_exited.emit()
	tool._physics_process(0.0)
	_check(tool.pending.is_empty() and not tool.panel.visible and rack.loadout_key == Equipment.KNIGHT_KEY,"focus loss discards queued change")
	tool.open_for(rack)
	tool.choices.select(tool._keys.find(Data.KEY))
	tool._queue()
	player.set_mode(PlayerController.Mode.BUILD)
	player.set_mode(PlayerController.Mode.SELECT)
	tool._physics_process(0.0)
	_check(tool.pending.is_empty() and not tool.panel.visible and rack.loadout_key == Equipment.KNIGHT_KEY,"tool change discards queued change")
	player.set_mode(PlayerController.Mode.SELECT)
	tool.open_for(rack)
	tool.choices.select(tool._keys.find(Data.KEY))
	tool._queue()
	_check(Equipment.load_data(Data.catalog()),"valid catalog reload")
	tool._physics_process(0.0)
	_check(not tool.panel.visible and tool.pending.is_empty() and rack.loadout_key == Equipment.KNIGHT_KEY,"catalog replacement invalidates stale choices")
	rack.faction_id = Faction.Id.HOSTILE
	_check(not tool.open_for(rack),"enemy rack cannot be inspected")
	rack.faction_id = Faction.Id.PLAYER
	tool.open_for(rack)
	tool.choices.select(tool._keys.find(Data.KEY))
	tool._queue()
	rack.charges = 1
	rack.equipment_resource_id = world.reserve_resource_id()
	var occupied_id := rack.equipment_resource_id
	tool._physics_process(0.0)
	_check(rack.loadout_key == Equipment.KNIGHT_KEY and rack.equipment_resource_id == occupied_id,"execution rechecks a delivery arriving after GUI press")
	before_id = world._entity_registry.next_id
	tool._refresh()
	_check(world._entity_registry.next_id == before_id and tool.choices.disabled,"occupied inspection remains read-only")
	rack.reset_inventory()
	tool.open_for(rack)
	tool.choices.select(tool._keys.find(Data.KEY))
	tool._queue()
	var cell := Vector3i(10,1,10)
	world._register_block(cell,C.BlockType.WEAPON_RACK,0,C.BlockType.WOOD_PLANK)
	world._sync_functional_blocks()
	var built := world.get_rack_at(cell)
	_check(tool.open_for(built),"built rack inspector opens")
	tool.choices.select(tool._keys.find(Data.KEY))
	tool._queue()
	world._register_block(cell,C.BlockType.WEAPON_RACK,0,C.BlockType.WOOD_PLANK)
	tool._physics_process(0.0)
	_check(not tool.panel.visible and tool.pending.is_empty() and built.loadout_key == Equipment.KNIGHT_KEY,"same-cell replacement rejects stale rack request even if node survives")
	tool.open_for(rack)
	tool.choices.select(tool._keys.find(Data.KEY))
	tool._queue()
	var saver := root.get_node("SaveManager")
	_check(saver.save_game(world) == OK and saver.load_game(world) == OK,"actual compressed Save/Load succeeds")
	tool._physics_process(0.0)
	rack = world.get_weapon_rack()
	_check(not tool.panel.visible and tool.pending.is_empty() and rack.loadout_key == Equipment.KNIGHT_KEY,"load closes stale inspector and pending request")
	if DisplayServer.get_name() != "headless":
		world.enable_controls = true
		player.set_physics_process(true)
		scene.get_node("CameraBase").set_view(world.to_global(Vector3(rack.cell)+Vector3(0.5,0.7,0.5)),40.0,-35.0,12.0,true)
		await process_frame
		await physics_frame
		var camera := root.get_camera_3d()
		var front_worker := world.get_workers()[0] as WorkerAI
		var worker_position := front_worker.global_position
		var toward := camera.global_position-rack.global_position
		toward.y = 0.0
		front_worker.global_position = rack.global_position+toward.normalized()*0.8
		var worker_point := camera.unproject_position(front_worker.global_position+Vector3.UP*0.85)
		await _click(worker_point)
		_check(not tool.panel.visible and front_worker in player.selected_workers,"front worker remains selectable instead of inspecting rack behind its capsule")
		front_worker.global_position = worker_position
		# Selecting a worker opens orders over the old centered ray. Pan the camera
		# to visible world space; keep genuine clicks and UI hit-test assertions.
		var rack_target := rack.global_position+Vector3(0,0.6,0)
		var screen_target := Vector2(-1,-1)
		for row:float in [0.2,0.3,0.4]:
			for column:float in [0.4,0.5,0.6,0.7]:
				var candidate := root.get_visible_rect().size*Vector2(column,row)
				if not hud.is_pointer_over_ui(candidate):
					screen_target=candidate
					break
			if screen_target.x>=0:break
		_check(screen_target.x>=0,"visible world point exists without hiding any HUD panel")
		var depth := (rack_target-camera.global_position).dot(-camera.global_basis.z)
		var screen_world := camera.project_position(screen_target,depth)
		var camera_base := scene.get_node("CameraBase") as Node3D
		camera_base.set_view(camera_base.global_position+rack_target-screen_world,40.0,-35.0,12.0,true)
		await process_frame
		await physics_frame
		var point := camera.unproject_position(rack.global_position+Vector3(0,0.6,0))
		_check(not hud.is_pointer_over_ui(point),"rack selection ray is outside HUD")
		await _click(point)
		_check(tool.panel.visible,"genuine LPM opens rack inspector")
		for frame in range(5): await process_frame
		tool._refresh()
		for frame in range(3): await process_frame
		await _click(tool.choices.get_global_rect().get_center())
		_check(tool.choices.get_popup().visible,"genuine dropdown click opens popup")
		var popup: PopupMenu = tool.choices.get_popup()
		for attempt in range(4):
			if popup.get_focused_item() == tool._keys.find(Data.KEY): break
			await _key(KEY_UP)
		_check(popup.get_focused_item() == tool._keys.find(Data.KEY),"genuine popup navigation reaches desired item")
		await _key(KEY_ENTER)
		_check(tool.choices.selected == tool._keys.find(Data.KEY),"genuine dropdown keyboard selects custom kit")
		await _click(tool.apply.get_global_rect().get_center())
		_check(rack.loadout_key == Equipment.KNIGHT_KEY and tool.pending.size() == 1,"genuine apply uses queued command")
		tool._physics_process(0.0)
		_check(rack.loadout_key == Data.KEY,"genuine apply changes empty rack through physics command")
		for ui_scale: float in [0.75,1.0,1.25,1.5]:
			_scale(ui_scale)
			await process_frame
			await process_frame
			tool._refresh()
			await process_frame
			_check(root.get_visible_rect().encloses(tool.panel.get_global_rect()),"inspector fits supported scale %s"%ui_scale)
			_check(hud.is_pointer_over_ui(tool.panel.get_global_rect().get_center()),"inspector blocks click-through scale %s"%ui_scale)
		_scale(1.0)
		await process_frame
		tool._refresh()
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png("res://output/rack-loadout-inspector.png") == OK,"inspector real GPU image exported")
	scene.free()
	print("%s: rack loadout inspector (%d checks, %d failures)."%["PASS" if failures == 0 else "FAIL",checks,failures])
	quit(0 if failures == 0 else 1)

func _scale(value: float) -> void:
	var settings := root.get_node("SettingsManager")
	var values: Dictionary = settings.get_settings()
	values.ui_scale = value
	settings.apply_settings(values,false)
