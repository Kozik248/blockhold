extends SceneTree
## Real input dispatch + physics ray occlusion for the Summon tool.

const Tasks = preload("res://scripts/ai/task_manager.gd")
var _checks := 0
var _failures := 0
var _completed := false
var _scene: Node3D
var _world: VoxelWorldManager
var _player: PlayerController
var _hud: MainHUD
var _crystal: HomeCrystal
var _camera: Camera3D
var _tasks: TaskManager


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: " + description)


func _run() -> void:
	root.size = Vector2i(1280, 800)
	await _exercise()
	_check(_completed, "Summon input integration reaches completion without script errors")
	if is_instance_valid(_scene):
		_scene.free()
	print("%s: summon UI (%d checks, %d failures)." % ["PASS" if _failures == 0 else "FAIL", _checks, _failures])
	quit(0 if _failures == 0 else 1)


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


func _orders() -> int:
	var count := 0
	for task: Dictionary in _tasks.tasks:
		if task.type == Tasks.TaskType.SUMMON_WORKER:
			count += 1
	return count


func _exercise() -> void:
	_scene = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	_world = _scene.get_node("VoxelWorldManager")
	_world.preset = 3
	root.add_child(_scene)
	_world.set_physics_process(false)
	_world.get_node("WorkerAI").set_physics_process(false)
	_world.get_node("EnemySpawner").set_physics_process(false)
	_tasks = _world.get_node("TaskManager")
	_tasks.clear_tasks()
	_player = _scene.get_node("PlayerController")
	_hud = _scene.get_node("MainHUD")
	_crystal = _world.get_home_crystal()
	_crystal.reset_crystal(true)
	_crystal.set_physics_process(false)
	_scene.get_node("CameraBase").set_process(false)
	_camera = Camera3D.new()
	_scene.add_child(_camera)
	_camera.global_position = _crystal.global_position + Vector3(0, 7, 11)
	_camera.look_at(_crystal.global_position + Vector3.UP * 0.8)
	_camera.current = true
	await process_frame
	await process_frame
	await physics_frame
	await physics_frame
	await _click(_hud._tool_buttons[MainHUD.SUMMON].get_global_rect().get_center())
	_check(_player.mode == PlayerController.Mode.SUMMON and _orders() == 0,
		"actual GUI click selects Summon without creating a task underneath")
	var crystal_screen := _camera.unproject_position(_crystal.global_position + Vector3.UP * 0.8)
	_check(not _hud.is_pointer_over_ui(crystal_screen), "visible crystal projects outside the tool panels")
	var ground_screen := _camera.unproject_position(_world.to_global(Vector3(10.5, 1.001, 8.5)))
	await _click(ground_screen)
	_check(_orders() == 0 and _hud._status.text.contains("bezpośrednio"),
		"clicking terrain beside the crystal cannot order a summon")
	# The nearest collider must win, whether it is terrain, rack or tree.
	for layer in [2, 8, 16]:
		var obstacle: CollisionObject3D = StaticBody3D.new() if layer == 2 else Area3D.new()
		obstacle.name = "PickArea"
		obstacle.collision_layer = layer
		obstacle.collision_mask = 0
		var collision := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3.ONE * 1.2
		collision.shape = shape
		obstacle.add_child(collision)
		_scene.add_child(obstacle)
		obstacle.global_position = _camera.global_position.lerp(_crystal.global_position + Vector3.UP * 0.8, 0.7)
		await physics_frame
		await physics_frame
		await _click(crystal_screen)
		_check(_orders() == 0 and _hud._status.text.contains("bezpośrednio"),
			"collider on layer %d blocks picking through to the crystal" % layer)
		obstacle.free()
		await physics_frame
		await physics_frame
	# Check the deferred boundary explicitly: the screen click itself only stores intent.
	_player.set_physics_process(false)
	await _click(crystal_screen)
	_check(_orders() == 0 and _player._clicks.size() == 2,
		"click on visible crystal does not create work outside the physics tick")
	_player.set_physics_process(true)
	await physics_frame
	await physics_frame
	_check(_orders() == 1 and _hud._status.text.contains("czeka na 1 rudę"),
		"direct crystal ray creates an ore-funded Summon order and explains waiting")
	await _click(crystal_screen)
	_check(_orders() == 2, "two intentional crystal clicks enqueue exactly two paid rituals")
	await physics_frame
	await physics_frame
	_check(_orders() == 2 and _player._clicks.is_empty(), "processed mouse input is not replayed in later physics ticks")
	_tasks.clear_tasks()
	_crystal.take_damage(_crystal.health)
	await physics_frame
	await physics_frame
	await _click(crystal_screen)
	_check(_orders() == 0, "destroyed crystal cannot accept Summon input")
	_completed = true
