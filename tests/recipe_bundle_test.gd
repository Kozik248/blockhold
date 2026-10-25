extends SceneTree
const Fixture = preload("res://tests/task_marker_fixture.gd")
const Bundles = preload("res://tests/recipe_bundle_catalog_test.gd")
const E = preload("res://scripts/economy/economy_catalog.gd")
const C = preload("res://scripts/economy/block_catalog.gd")
const Cmd = preload("res://scripts/system/game_command.gd")
const Intent = preload("res://scripts/ai/task_intent.gd")
const STATION := Vector3i(8,1,8)
var checks := 0
var failures := 0
var notifications := 0
var notified_rows := 0
func _initialize() -> void: call_deferred("_run")
func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + text)
func _run() -> void:
	var scene := Fixture.create(self)
	var world := scene.get_node("VoxelWorldManager") as VoxelWorldManager
	_check(E.load_data(Bundles.data()) and C.register_scene(load("res://scenes/fixtures/test_loom.tscn")), "bundle fixture installs")
	world._register_block(STATION,46 as C.BlockType,0,C.BlockType.WOOD_PLANK)
	Fixture.sync(world)
	var tasks := world.get_task_manager()
	tasks.tasks_changed.connect(func(): notifications += 1; notified_rows = tasks.tasks.size())
	var command := world.make_world_command(Cmd.Kind.CRAFT,STATION,{"batches":2,"bundle_key":"test.textiles"})
	var old := command.duplicate(true)
	old.version = 23
	_check(Cmd.valid(command) and not Cmd.valid(old), "bundle payload requires v24 while historical kinds retain IDs")
	_check(world.execute_game_command(command).accepted == 4 and tasks.tasks.size() == 4, "two copies expand into four separate recipe intents")
	_check(notifications == 1 and notified_rows == 4, "observers see one complete compound insertion")
	var keys: Array = tasks.tasks.map(func(t: Dictionary): return t.recipe_key)
	_check(keys == ["test.loom","test.fabric","test.loom","test.fabric"], "expansion preserves copy and component order")
	_check(tasks.tasks[0].requirements == [32,32,32,6] and tasks.tasks[1].requirements.size() == 10, "each recipe retains its own full input cost")
	var snapshot := world.serialize()
	var ids: Array = snapshot.task_intents.map(func(t: Dictionary): return t.id)
	var unique_ids: Dictionary = {}
	for id: int in ids: unique_ids[id] = true
	_check(snapshot.task_intents.all(func(t: Dictionary): return t.version == 2 and t.quantity == 1 and not t.has("bundle_key")) and unique_ids.size() == 4, "save contains ordinary durable recipes without a synthetic bundle item")
	_check(world.execute_game_command(command).accepted == 0 and tasks.tasks.size() == 4, "command replay cannot duplicate a bundle")
	_check(world.deserialize(snapshot) == OK and world.serialize().task_intents.map(func(t: Dictionary): return t.id) == ids, "normal Save/Load preserves every component ID and order")
	var first: int = snapshot.task_intents[0].id
	_check(world.execute_game_command(world.make_world_command(Cmd.Kind.CANCEL_INTENT,Vector3i.ZERO)).accepted == 0, "untargeted cancellation cannot remove a component")
	var cancel := world.make_game_command(Cmd.Kind.CANCEL_INTENT,[],Vector3i.ZERO,first)
	_check(world.execute_game_command(cancel).accepted == 1 and tasks.tasks.size() == 3 and tasks.tasks[0].recipe_key == "test.fabric", "each expanded recipe is independently cancellable")
	var base_count := tasks.tasks.size()
	for payload: Dictionary in [{"batches":0,"bundle_key":"test.textiles"},{"batches":true,"bundle_key":"test.textiles"},{"batches":1,"bundle_key":4},{"batches":1,"bundle_key":""},{"batches":1,"bundle_key":"test.textiles","recipe_key":"test.loom"},{"batches":1,"bundle_key":"missing"},{"batches":11,"bundle_key":"test.textiles"}]:
		var entity_next: int = world._entity_registry.next_id
		var task_next: int = tasks._next_id
		var before := notifications
		_check(world.execute_game_command(world.make_world_command(Cmd.Kind.CRAFT,STATION,payload)).accepted == 0 and tasks.tasks.size() == base_count and entity_next == world._entity_registry.next_id and task_next == tasks._next_id and notifications == before, "invalid compound order leaves queue, both ID allocators and observers untouched: " + str(payload))
	var foreign := world.make_world_command(Cmd.Kind.CRAFT,STATION,{"batches":1,"bundle_key":"test.textiles"})
	_check(world.execute_game_command(foreign,Faction.Id.HOSTILE).accepted == 0 and tasks.tasks.size() == base_count, "untrusted faction cannot order a bundle")
	world._register_block(Vector3i(11,1,8),C.BlockType.FORGE,0,C.BlockType.STONE)
	_check(world.execute_game_command(world.make_world_command(Cmd.Kind.CRAFT,Vector3i(11,1,8),{"batches":1,"bundle_key":"test.textiles"})).accepted == 0, "bundle cannot execute on a foreign station")
	var stale := world.make_world_command(Cmd.Kind.CRAFT,STATION,{"batches":1,"bundle_key":"test.textiles"})
	world._register_block(STATION,46 as C.BlockType,0,C.BlockType.WOOD_PLANK)
	_check(world.execute_game_command(stale).accepted == 0, "physical station replacement rejects the complete old order")
	tasks.clear_tasks()
	_check(tasks.add_craft_bundle(STATION,10,"test.textiles") == 20 and tasks.tasks.size() == 20, "ten two-recipe copies fit exactly the twenty-order boundary")
	tasks.clear_tasks()
	for index in range(Intent.MAX_PENDING - 1): tasks.tasks.append({"intent_id":index + 1})
	var next: int = world._entity_registry.next_id
	_check(tasks.add_craft_bundle(STATION,1,"test.textiles") == 0 and tasks.tasks.size() == Intent.MAX_PENDING - 1 and next == world._entity_registry.next_id, "combined capacity rejects before creating even the first recipe")
	tasks.clear_tasks()
	world._entity_registry.next_id = Intent.MAX_ID - 1
	_check(tasks.add_craft_bundle(STATION,1,"test.textiles") == 0 and tasks.tasks.is_empty() and world._entity_registry.next_id == Intent.MAX_ID - 1, "combined identity budget rejects before allocation")
	scene.free()
	E.load_data(JSON.parse_string(FileAccess.get_file_as_string(E.SOURCE)))
	C.reload_defaults()
	print("%s: recipe bundles (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL",checks,failures])
	quit(0 if failures == 0 else 1)
